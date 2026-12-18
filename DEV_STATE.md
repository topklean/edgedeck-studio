# État de développement

## Lot 16 — migration historique ciblée, en qualification (2026-12-18)

- Base exclusive main `35a18d60a3abbec02517f850f5829a34c2e142e4f84d38ad992456b00f6a84b4`, fusion PR #16, arbre `088f13c4a454ed90618f878fb9cc0d1ad1db4fe4cbeacdb9b1ac38f08511580e`. Branche `feature/lot16-migration`, VERSION 0.6.9. Origin/fetch/état propre vérifiés. Migration partagée Core/Twitch/Studio : reprise élargie pour la frontière ; lectures ciblées des consommateurs et contrats, pas de réanalyse des autres modules sans impact.
- Bénéfice retenu : sortir du Core les quatre règles métier historiques de normalisation Twitch (préférences de liste, options et opacité du bandeau, profil de latence), un propriétaire pur [TwitchPreferences.js](modules/twitch/TwitchPreferences.js), aucune dépendance remontante du module. Les façades Layout et LayoutOptions et leurs signatures, le store, rôles, schéma 1, données opaques, catalogue, services, QML, thèmes et navigation restent inchangés. Aucun manifeste fictif, migration de données, nouvelle API ou extension des contrats ; Waveform/Devices inchangés. Pas de migration générale du catalogue. Règles exactes, fallback contour global du lecteur, limites, types et valeurs préservés.
- Gate préalable 77 (185 Python, 60 JS, Bash/AST/JSON/149 SVG PASS), lint Qt6/composants/INI/smoke SKIP. Aucune dérogation active, aucun refactoring QML : extraction JS pure uniquement. L'import Qt natif doit néanmoins être qualifié sur poste compatible. Pas de modification d'outil ou système, environnement privé HOME/XDG/TMPDIR et utilisateur non-root.
- Régression dédiée `node tests/test_twitch_preferences.js` : 151 assertions PASS, module/2 façades, données invalides, limites, idempotence, coexistence lecteur/deux listes/vidéo, round-trip et paramètres opaques. Comparaison ponctuelle avec les fonctions/graphes JS exacts de la base lus par git show : 6 148 comparaisons exactes PASS, dont 87 cas de coexistence avec snapshot et lecture croisée base/candidat. Modules core/twitch/studio et test-contracts PASS (0). FileView réel SKIP (77, Quickshell absent).
- Gate final 77 : hors interface PASS (185 Python, 61 JS, Bash/AST/JSON/149 SVG), lint Qt6 SKIP, composants/INI SKIP, smoke SKIP (outils manquants). Aucun FAIL ; aucun PASS natif, compte ou matériel déduit. [Preuves](docs/VALIDATION.txt). Fichiers QML, Layout, validation/persistance/store/catalogue et VERSION vérifiés identiques à la base. Seules preuves documentaires ajoutées après gate.
- PR en brouillon pour validation. [Recette](docs/QA.md#lot-16--migration-ciblée-des-préférences-twitch) : contrôler imports natifs, bandeau, profils, préférences par wid, aperçu passif, persistance et rollback sur copies. Gate strict 0 et recette réelle à confirmer sans nouvelle dérogation ; aucune fusion ni clôture. Retour arrière par maintien de main ou revert du lot (restauration du code historique, données compatibles sans migration entre les deux états). Lot 17 non engagé ; reprise ciblée reste active uniquement pour les périmètres locaux démontrés.

## Lot 15 — clôture et activation explicite de la reprise ciblée (2026-12-18)

- PR #16, candidat distant `3cfa5f8b5cee405fd4d17fbe5462c8910bbed4bb63b8d8883bac92ea42d47bc8` (arbre `ca257fa964576ef47d2d110d47b6da3db8d0bc621f68a7385ef0370af2ca9b79`), base main `99d9679`. Le mainteneur déclare « lot 15 ok. bon pour accord », puis confirme les quatre points demandés (gate final 0, FileView PASS, Lab Quickshell PASS et recette réelle Waveform/Devices/coexistence PASS) par « arrête de demander. c'est bon j'ai déjà confirme. go ». Qualification acceptée globalement ; SHA exact du poste, journaux, versions des outils et détail individuel M01–M06 non transmis. Aucun PASS individuel supplémentaire déduit.
- Conteneur sur candidat : gates 77, hors interface PASS (185 Python, 60 JS, Bash/AST/JSON/149 SVG), Qt/Quickshell, FileView et Lab SKIP. Ces résultats ne sont pas transformés en PASS. Qualification retenue sur déclaration du mainteneur, aucune dérogation nouvelle. La coexistence et les contrats sont acceptés dans les limites disponibles ; Waveform reste natif et M02 n'expose ni API audio générique ni registre de widgets persistants. Aucun multi-Deck actif.
- Clôture documentaire : suite globale PASS (0 : 185 Python, 60 JS, Bash/AST/JSON/149 SVG) ; activation explicite et synchronisée dans AGENTS, EXTENSION_DEVELOPMENT et DEV_STATE, index/contextes mis à jour. Régime ciblé actif seulement pour un périmètre local démontré, reprise globale obligatoire pour les changements partagés, incertains ou non documentés. Les contrôles Git, gates et recettes restent intacts. VERSION 0.6.9, aucune publication stable, aucun changement de code, test, ressource ou contrat. Aucun lot 16 engagé. Retour arrière : revert de la fusion PR #16 avec premier parent, sans migration, retour au régime global.

## Lot 15 — qualification croisée engagée, non clôturable (2026-12-18)

- Base exclusive main `99d967985badb98fba984dd45e2f28ff767800d1c032f9099d7d4082812eb803` (fusion PR #15), arbre vérifié `15c9c730541d64c3b036df9ed6c90bed9c6d5652d94e9fe7c31621547fc81257`. Branche `feature/lot15-qualification`, VERSION 0.6.9. Le mainteneur autorise le lot 15 sans reconduction de la dérogation lot 14. Aucun accès au compte, système ni matériel réel, HOME/XDG/TMPDIR privés, utilisateur non-root.
- Gate préalable et final strict : 77 chacun, hors interface PASS (185 Python, 60 JS, Bash/AST/JSON/149 SVG), lint Qt6 SKIP (version non confirmée), composants/INI SKIP (qtchooser cible absente), smoke SKIP (quickshell/sway/swaymsg absents). Aucun FAIL hors interface ni refactoring QML.
- Contrats/core, studio, audio, design, tests JS Waveform/Devices/coexistence et registre Devices statique PASS (0). Tests-plugin Devices, trois montages Lab fixtures, test-store FileView SKIP (77, Quickshell absent). Sur worktree QA isolé depuis la même base : création de mesure et panneau, statiques PASS ; recréation et kind natif cpu refusés comme prévu (1), SHA des exemples inchangés, aucun dossier cpu, seuls deux dossiers non suivis ; montage des exemples SKIP 77. Aucun exemple publié.
- [Matrice de sortie](docs/QA.md#lot-15--qualification-croisée-et-stabilisation) ajoutée : confronter M01–M06 et les deux pilotes aux preuves natives, FileView, Lab, contrôles réels et recettes antérieures. Le gate sur dashboard vide n'établit pas le montage des pilotes ni le rendu. Limite structurelle documentée : Waveform reste kind natif, M02 en mémoire et capacités metrics/stream, aucune injection générique audio ni registre de widgets persistants. Ne pas qualifier une capacité indisponible ; décision explicite et preuves requises avant activation.
- [Preuves](docs/VALIDATION.txt). PR en brouillon de qualification ; pas de code, tests, scripts, ressources, contrat, migration, VERSION ou règles de reprise modifiés. Seule la documentation de qualification et de suivi est ajoutée. Sur poste compatible, rejouer les commandes et recettes de la matrice sur le SHA publié, consigner codes, versions et réserves. Sans gate strict 0 et qualification réelle, ni clôture/fusion du lot 15, ni activation explicite de la reprise ciblée. Aucun lot 16 engagé. Retour arrière : conserver main ou revert du lot de documentation, sans migration.

## Lot 14 — clôture sous dérogation limitée (2026-12-18)

- PR #15, base main `571fe62`, candidat distant `aa54ea4f386fcfe896c264546bba3c04e9b08d7a6b6481b4cba45f4f01eb96cd` (arbre `828a0d8c57df8670e8db96e4c9b27fa60332cf1ee9669f33c4eeeaba9f9415bb`). Le mainteneur déclare « lot 14 validé. » puis « Je confirme la fusion de la PR #15 avec les SKIP résiduels (gate 77), pour le lot 14 uniquement. Clôture le lot 14 et engage le lot 15 sans reconduire cette dérogation. »
- Recette acceptée globalement ; SHA du poste, journaux individuels, détails Qt/INI/Lab/smoke et scénario de coexistence non communiqués. Aucun PASS runtime supplémentaire déduit. Conteneur : gate 77, hors interface PASS (185 Python, 60 JS, Bash/AST/JSON/149 SVG), Qt/Quickshell SKIP.
- Clôture strictement documentaire, suite globale PASS (0 : 185 Python, 60 JS, Bash/AST/JSON/149 SVG) ; VERSION 0.6.9 conservée. Aucun changement de code, tests, scripts, ressources ou modes ; Qt et recette réelle non relancés. La dérogation expire à la fusion et ne s'applique pas au lot 15. Retour arrière par revert de la fusion avec premier parent, sans migration.
- Lot 15 autorisé par le mainteneur ; qualification réelle des contrats, pilotes et coexistence encore exigée, reprise ciblée inactive jusqu'à gate compatible et activation explicite. Aucun lot 16 engagé.

## Lot 14 — validation du parallèle, qualification ouverte (2026-12-18)

- Base exclusive main `571fe6276a3630bfdd6969fe99b935d2ce8e854a9461d74a9cf58c6685425d04` (PR #14), confirmée par comparaison GitHub ; arbre local identique. VERSION 0.6.9. Gate préalable 77 : hors interface PASS (185 Python, 59 JS, Bash/AST/JSON/149 SVG), Qt/Quickshell SKIP. Aucune dérogation active, aucun refactoring QML.
- Deux worktrees depuis cette même base : `feature/lot14-waveform-check` (commit local `e09af8f239c03984ee8ab03f59cb1494f0d3859b20accf10697098566c8e5915`, uniquement test Waveform et contexte local) ; `feature/lot14-devices-check` (commit local `43fc10b675a1b94c02a17f8438d8a4938d06f29df7273aa520a9ee466b1154e1`, uniquement test Devices et contexte local). Isolation M04 par wid et frames, indépendance de deux projections Devices, perte/restauration de cible ; tests propres et modules ciblés PASS.
- Intégration par fusions sans résolution manuelle sur `feature/lot14-parallel` (local `ca33ca8`), ordre inverse sur worktree détaché (`05340fa`) : même arbre `84702073bd215a6da774e722539a5b062416fdd0a9097ca8c3f58e312e45e611`. Aucun changement central applicatif. Ajout après intégration du test commun JS (registre M01 réel, M03, M04, broker et Devices simulés) et du test Qt avec doubles ; ce dernier ne monte pas le widget Quickshell réel. Les commits locaux et publiés par API peuvent différer ; les arbres sont vérifiés à la publication.
- Candidat intégré : tests Core, Studio, Audio, Design, contrats, Devices statique, coexistence JS PASS ; Lab Devices SKIP 77 (Quickshell absent). Gate final strict 77 : hors interface PASS (185 Python, 60 JS, Bash/AST/JSON/149 SVG), lint Qt6 SKIP, composants/INI SKIP, smoke SKIP (quickshell/sway/swaymsg absents). Aucun résultat natif ni matériel déduit. [Preuves](docs/VALIDATION.txt).
- Aucun changement applicatif, ni contrat, schéma, persistance, thème, sélection physique, service ou dépendance ; association Devices toujours en mémoire. Qualification ouverte, PR en brouillon sans fusion. [Recette](docs/QA.md#lot-14--validation-du-parallèle) à rejouer sur le SHA publié avec environnement compatible ; noter résultats et éventuelle décision de qualification explicite. Retour arrière : rester sur main ou revert du lot après intégration, sans migration. Aucune activation de reprise ciblée ni anticipation du lot 15.

## Lot 13 — clôture sous dérogation limitée (2026-12-18)

- PR #14, base main `ebfd444`, candidat distant `574d93d61095ea76b2e45278fe6167c5c10e1061d6841eb975f8fc673f31f8a9` (arbre `d600b32cd3935b13513eeaa5f065ddd38dbc794eb64f66e2aa720a9f772dfa4d`), applicatif identique à 5e010e7. Le mainteneur déclare « La recette Devices est validée. J’accepte les SKIP résiduels pour cette fusion uniquement. Tu peux fusionner la PR #14, clôturer le lot 13 et préparer le prompt pour le lot 14. »
- Poste mainteneur : lint PASS, composants PASS, Studio INI PASS (écriture sur disque), smoke SKIP (sway/swaymsg absents), hors interface SKIP (77, motif non communiqué), gate 77. Recette acceptée globalement ; SHA du poste, versions Qt/Quickshell, décompte individuel des composants, détail de chaque scénario et résultat du Lab non communiqués. Aucun PASS individuel déduit. Conteneur sur le candidat distant : gate 77, hors interface PASS (185 Python, 59 JS, Bash/AST/JSON/149 SVG), autres étapes SKIP. Voir [preuves](docs/VALIDATION.txt).
- Clôture documentaire uniquement, suite globale PASS (185 Python, 59 JS, Bash/AST/JSON/149 SVG) ; fichiers applicatifs, tests, scripts, ressources et VERSION identiques au candidat. Qt, INI, smoke et recette non relancés. VERSION 0.6.9 conservée. L'association du Deck reste simulée en mémoire, aucun multi-Deck actif ; coexistence à vérifier au lot 14 et qualification réelle croisée au lot 15. Aucune publication stable.
- La dérogation expire à la fusion de la PR #14 ; elle ne vaut ni gate 0 ni dispense pour les lots suivants. Retour arrière par revert de la fusion avec premier parent, sans migration. Reprise ciblée inactive jusqu'à l'activation explicite du lot 15. Lot 14 non engagé.

## Lot 13 — pilote Devices en qualification (2026-12-18)

- Base exclusive `main` `ebfd44413932cdb729a3c33ba2c5d6b3c1fe62102c520482e9226801b01438aa`, clone HTTPS avec CA fournie par l'environnement, origin/fetch/tête/état propre vérifiés. Branche `feature/lot13-devices`, candidat applicatif local `392e87a2b116e86c4c396ddbf48e8a254a32fe3f4f306362020e82a61bc0abb6`, commit distant API `5e010e77c3f65d9def30f4ada894810c84c41f8f73469477c03bbfc7f3b8ac71` (arbre identique `719d99f209398c40c01c1d3e797e7906a8d9145e0990a71c5961593767643541`). Push HTTPS direct sans authentification : publication par API GitHub, blobs et modes vérifiés. La référence acceptée et VERSION 0.6.9 sont inchangées.
- [Devices](plugins/devices/MODULE_CONTEXT.md) : manifeste M01, onglet M03 sans modification du shell, de StudioWindow ni de l'hôte ; palette/composants existants. Entrée native bornée à Quickshell.screens et aux deux variables de lancement. Contrat M06/design et projection [Deck/cible](docs/contracts/deck-target.md) inchangés. Association explicite, en mémoire uniquement, avec refus des noms ambigus et conservation du nom absent. Diagnostic conservateur : deux sorties Deck uniques aux dimensions connues et une sortie Studio distincte ; ni activation réelle, ni preuve de multi-Deck, ni tactile connu. Aucun accès au store, aucune écriture, aucun nouveau protocole, adaptateur ou service. Waveform non modifié.
- Gate préalable 77 (hors interface PASS : 185 Python, 58 JS, Bash/AST/JSON/149 SVG). Aucun refactoring QML, seulement ajout d'une page autonome et tests ; aucune dérogation active ou reconduite. Les contrôles Qt et Quickshell sont indisponibles. Conteneur non root, HOME/XDG/TMPDIR privés ; aucun accès compte, matériel ou configuration réels.
- [Preuves](docs/VALIDATION.txt) : modules Core/Studio/Design, registre statique et test-contracts PASS. Test Devices JS PASS (registre réel, parité, projections, refus, préconditions, intentions QML simulées) ; premier essai FAIL du garde statique qui confondait windowVisible avec win, correction de délimitation et reprise PASS sans retrait de contrôle. Test-plugin et dev-plugin montage SKIP 77 (Quickshell absent). Gate final 77, suite globale PASS (185 Python, 59 JS, Bash/AST/JSON/149 SVG). Lint Qt 6, composants/INI (dont DevicesView), smoke et recette native SKIP.
- PR en brouillon pour validation, aucune fusion ni clôture. Rejouer le gate et la [recette du lot 13](docs/QA.md#lot-13--qualification-du-pilote-devices) sur le SHA de la PR avec Qt/Quickshell compatibles ; conserver le résultat de chaque contrôle. Retour arrière : maintenir main ou revert du commit du lot après intégration, sans migration ni modification des données ; sauvegarder les réglages avant toute recette. Reprise ciblée inactive jusqu'à activation explicite au lot 15 ; lots 14+ non engagés.

## Lot 12 — clôture sous dérogation limitée (2026-12-18)

- PR #13, base main 27af06c, candidat f0f141c (arbre c657102e0f941ddbb11b1918504a154cf1dba32a67c0a8fffc5675f5940d3589). Le mainteneur déclare « lot 12 validé. tu peux cloturer et préparer le prompt pour lot 13 » puis accepte explicitement les SKIP résiduels pour cette fusion uniquement. Acceptation globale : aucun SHA de poste, résultat individuel Qt/INI/smoke ni détail de recette communiqué. Gate conteneur 77 inchangé ; voir [preuves](docs/VALIDATION.txt).
- Clôture documentaire de la qualification du candidat identique sur le plan applicatif ; suite globale de clôture PASS (185 Python, 58 JS, Bash/AST/JSON/149 SVG). Qt et recette réelle non relancés. VERSION 0.6.9 conservée ; aucune publication stable, activation de reprise ciblée ou engagement du lot 13. La limite M01/M02 native demeure, la qualification croisée reste au lot 15.
- PR #1 reprise dans l’ascendance de la PR #13, ne pas la fusionner séparément. Retour arrière par revert de la fusion avec premier parent, préserver la configuration enrichie et restaurer une copie compatible sans audio_waveform avant lancement de l’ancien catalogue. Les deux dérogations du lot 12 expirent au plus tard à cette fusion.

## Lot 12 — pilote Audio Waveform en qualification (2026-12-18)

- Base main 27af06c, branche historique feature/audio-waveform cb9f989, PR #1 ; copie locale de main vérifiée sur l’arbre bba2259404e14353ed08d3bfed229db6b970d59a62987aa7c33c7fbcc89dc994. Nouveau candidat feature/lot12-waveform construit à partir des deux références, historique Waveform préservé. Version 0.6.9 inchangée.
- Gate préalable 77 : hors interface PASS (185 Python, 57 JS), lint Qt 6, composants/INI et smoke SKIP (outils indisponibles). Accord explicite du mainteneur « Oui, dérogation préalable limitée au lot 12 sur branche » : développement QML uniquement ; ne couvre pas fusion, ni qualification finale, expire avant intégration.
- [Pilote local](modules/audio/waveform/MODULE_CONTEXT.md) : dix formes de PR #1, contexte borné, broker unique et paramètres M04, fallback historique sans réécriture. Intégration native nécessaire : kind natif interdit par M01 et API audio non disponible dans M02. Pas de manifeste fictif ni activation anticipée.
- [Preuves](docs/VALIDATION.txt) : ciblés Core/Audio/Studio/Design PASS, global PASS (185 Python, 58 JS, Bash/AST/JSON/149 SVG), gate final 77 ; lint, composants/INI et smoke SKIP. Premier passage FAIL des attentes de catalogue/façade, ajustées uniquement pour le nouveau kind et alias ; deux essais JS hors TMPDIR isolé indisponibles, relances isolées PASS. Aucun PASS runtime. Recette [QA](docs/QA.md), aucun accès au compte ou au matériel réel. PR en brouillon, sans autorisation de fusion. Retour arrière : main et copie compatible sans audio_waveform ; préserver l’original.

## Lot 11 — clôture documentaire (2026-12-18)

- PR #12 sur main e83c9d9, candidat qualifié 52eff1d (arbre 03a6aba2ec7b4aa90af49779342aa8e57840a238b9098990bd2a7f8c8bcb2370). Le mainteneur donne le feu vert pour la validation finale. Critères documentaires de ROADMAP satisfaits : procédure de reprise, modèle de contexte local et frontières publiques explicites.
- Contrôles finaux : suite globale `./scripts/test.sh` PASS (0) sur l'état documentaire de clôture (185 Python, 57 suites JS, Bash, AST/JSON/149 SVG). Liens locaux, diff et identité des 468 fichiers non Markdown (blobs et modes) vérifiés. VERSION 0.6.9 conservée. Qt, INI, smoke, gate strict et recette matérielle non relancés conformément à RELEASE ; aucune nouvelle qualification runtime ni dérogation. CI non disponible sur le candidat.
- Clôture du périmètre documentaire uniquement à l'intégration de la PR #12. Reprise ciblée inactive jusqu'à l'activation explicite du lot 15 ; lot 12 et branche Waveform non engagés. Retour arrière par revert de la fusion avec premier parent, sans migration et sans suppression des extensions.

## Lot 11 — documentation et règles, en qualification (2026-12-18)

- Base distante `main` `e83c9d921ae7c135ae0e8ac5ed36a1b8d9973bf446edaa5ef4f824467075d709`, PR #11 fusionnée ; arbre `7da8c6111cf420cf080a39f0f207d3063de4032b7c4093f3e2f68fa8317916c4`. Clone HTTPS indisponible (certificat) ; copie API GitHub de 554 blobs et modes vérifiée, arbre local identique. VERSION 0.6.9 et schéma 1 conservés. Branche de qualification `docs/lot11-regles-extensions`.
- [Guide des extensions](docs/EXTENSION_DEVELOPMENT.md) : périmètres local et partagé, frontières réellement disponibles, deux régimes de reprise, [modèle local](docs/templates/PLUGIN_CONTEXT.md) à remplir manuellement. AGENTS, index, contextes, roadmap et QA synchronisés. Aucun code, manifeste, test, écran, migration, pilote ou branche Waveform modifié. Reprise ciblée inactive jusqu'à qualification des pilotes et activation explicite au lot 15. Les précédentes dérogations expirées ne sont pas reconduites.
- Suite globale `./scripts/test.sh` sur base et candidat PASS (0) avec HOME/XDG et TMPDIR isolés : 185 Python, 57 suites JS, Bash, AST/JSON/149 SVG. Revue des périmètres et des contrats publics, 312 liens locaux (chemins et ancres), `git diff --check` et identité des 468 blobs/modes non Markdown PASS ; 16 Markdown seulement. Qt, INI, smoke, gate strict et recette réelle non relancés selon RELEASE (livraison purement documentaire). `docs/VALIDATION.txt` inchangé ; aucun nouveau PASS runtime, matériel ou CI.
- PR sans fusion ; vérifier la qualification documentaire de [QA](docs/QA.md). Retour arrière par maintien de main ou revert du commit documentaire, sans migration ni restauration de données.

## Lot 10 — clôture sous dérogation limitée (2026-12-18)

- PR #11 sur main b6cc989, candidat corrigé ecb1181. Le mainteneur rapporte les trois montages PASS et le gate 77 après correction des URL, accepte explicitement les SKIP restants et autorise la fusion. Le détail des contrôles du gate sur poste et le SHA local ne sont pas communiqués. [Preuves](docs/VALIDATION.txt). Rendu Wayland non confirmé.
- Clôture documentaire uniquement, ./scripts/test.sh PASS en environnement isolé. VERSION 0.6.9 et schéma 1 conservés. [Recette](docs/QA.md) à rejouer pour lever les réserves. La dérogation expire à la fusion. Retour arrière par revert de la fusion avec premier parent, sans migration ni suppression des extensions créées par les développeurs.

## Lot 10 — correction ciblée des URL de contribution (2026-12-18)

- PR #11, candidat 379df5d testé sur le poste du mainteneur. Contrats SKIP (motif non communiqué). Les trois montages réels des modèles échouent : le journal Quickshell montre une URL sans séparateur entre la racine du projet et plugins/. Avertissement de compilation Quickshell sous Qt 6.12.0, runtime 6.12.1. Aucun changement de paquets ni diagnostic de la compatibilité binaire.
- Les hôtes M02 et M03 complètent le séparateur au moment de joindre le chemin validé M01. Correction de deux expressions QML, identité, activité, données, permissions et manifeste inchangés. Aucun refactoring.
- [Preuves](docs/VALIDATION.txt). Régression d’assemblage JS sur les deux racines, cas Qt avec et sans slash dans les deux hôtes. Reprendre la même copie de travail et rejouer les montages et tests composants avant fusion. Les exemples privés restent inchangés. VERSION 0.6.9 conservée.

## Lot 10 — automatiser les extensions, en qualification (2026-12-18)

- Branche feature/lot10-extensions sur main b6cc989439a7da58d7296e4c9cc9ca46a41e96e48aea386b52b730e7d30f5560. Arbre initial vérifié via GitHub. VERSION 0.6.9 et schéma 1 conservés.
- [Quatre commandes](plugins/README.md) et deux vues modèles sans service. Création exclusive, sélection M01, montage par le Lab et contrats via la suite core. Aucun changement du shell, des hôtes, du registre ou du store.
- [Preuves](docs/VALIDATION.txt). Contrats, design, studio et hors interface PASS. Gate initial et final 77. La sonde Qt hors écran ne qualifie ni Quickshell ni le rendu Wayland. Rejouer la [recette](docs/QA.md) avant fusion. Aucune dérogation reconduite.
- Retour arrière par maintien de main ou revert du lot. Les dossiers créés par les développeurs restent indépendants, sans migration ni suppression automatique.

## Lot 9 — clôture du correctif ContributionLab (2026-12-18)

- PR #10 sur main ebe34a6, correctif de test bc44495 puis suivi f0905e0. Le mainteneur accepte les SKIP restants pour cette fusion uniquement (registre ci-dessous). [Résultats](docs/VALIDATION.txt). Gate 77, rendu Wayland non confirmé.
- Clôture documentaire, ./scripts/test.sh PASS en environnement isolé. VERSION 0.6.9 inchangée. Retour arrière par revert de la fusion avec premier parent, sans migration.

## Lot 9 — retour de qualification du correctif (2026-12-18)

- PR #10, candidat bc44495. Le mainteneur rapporte composants et écriture INI PASS en exécution ciblée et dans le gate, lint PASS. Le gate passe de FAIL à SKIP (77). [Détail des contrôles](docs/VALIDATION.txt).
- Suivi documentaire uniquement, ./scripts/test.sh PASS en environnement isolé. VERSION 0.6.9 inchangée. Avant fusion, lever les SKIP restants ou obtenir une dérogation propre à la PR #10.

## Lot 9 — correction de ContributionLab en qualification (2026-12-18)

- Branche fix/lot9-qt-lab sur main ebe34a6 (PR #9). VERSION 0.6.9. Le mainteneur signale deux échecs Qt 6.12.1 malgré les trois montages Quickshell réussis. SHA du poste non communiqué. La dérogation initiale a expiré.
- Seul le test change de comportement. Il décode la configuration JSON comme lab.qml et contrôle le tableau des plugins avant le montage. [Résultats et limites](docs/VALIDATION.txt). Rejouer python3 scripts/test-qml.py components puis ./scripts/test-release.sh sur la branche avant fusion. Retour arrière par maintien de main ou revert du correctif sans migration.

## Lot 9 — Lab générique sous dérogation limitée (2026-12-18)

- Branche feature/lot9-lab sur main 5e657c4e4c966af9f029ffca77446dd779e4116386e249f8858392e157494322. Arbre de base vérifié par API GitHub, 5a2c442d77e34d467e3769b6ad5fac83b6d49d0cb90f64b13d00ef0cc30af653. VERSION 0.6.9 et schéma 1 conservés.
- [Lab](lab/README.md) pour une contribution interne validée M01. Hôtes existants, doubles metrics et stream, aperçu inactif et onglet sans service. Entrée Quickshell distincte à la racine. Aucune modification du shell, des services réels ou des données utilisateur.
- [Résultats](docs/VALIDATION.txt). Gate 77, montage et rendu non confirmés. Dérogation du mainteneur appliquée aux SKIP du lot 9 uniquement, voir registre. Pour lever les réserves, rejouer la [recette](docs/QA.md) sur cible compatible. Retour arrière par revert de la fusion avec premier parent, sans migration.

## Lot 8 — clôture sous dérogation limitée (2026-12-18)

- PR #8, candidat 6025533 sur main 2be1566. Le mainteneur autorise explicitement la clôture et la fusion avec les SKIP restants. Gate 77, lint, composants/INI, smoke et recette sur poste non exécutés. Aucun résultat Qt ou matériel déduit. [Preuves](docs/VALIDATION.txt).
- Le [contrat](docs/contracts/deck-target.md) reste hors shell. Seule la documentation change après le candidat. Suite ./scripts/test.sh PASS (175 Python, 56 JS, Bash, AST/JSON et 149 SVG). VERSION 0.6.9 et schéma 1 conservés. Pour lever les réserves, rejouer le gate et la [recette du lot 8](docs/QA.md) sur cible compatible.
- La dérogation expire à la fusion. Retour arrière par revert du commit de fusion de la PR #8 avec premier parent, sans migration.

## Lot 8 — contrat Deck et cible native en qualification (2026-12-18)

- Branche feature/lot8-multi-device sur main 2be1566204d2c4c51e0653c7d4176751f33c6f939d1561ab21561bae1ec80d32. Reprise via API GitHub, copie de travail identique à l’arbre distant 5f73a7bcdce851b20db598cc43d77d872f3e471a6e2f2431a927a379b19a17fa. Référence 0.6.9 et schéma 1 conservés.
- [Contrat](docs/contracts/deck-target.md) et projection JS pure, vérification de parité avec les bindings existants. Nom demandé conservé en cas de perte ou d’ambiguïté. Tactile inconnu. Le code de production ne consomme pas encore la projection. Aucun refactoring QML, nouvel écran actif, changement matériel, onglet Devices ou adaptateur.
- [Preuves](docs/VALIDATION.txt). Gate préalable et final 77, hors interface PASS. Dérogation du lot 7 expirée. Avant fusion, relever le SHA, rejouer le gate et la [recette du lot 8](docs/QA.md), dont le nouveau test Qt. PR en brouillon. Retour arrière par maintien de main ou revert du lot sans migration.

## Lot 7 — clôture M05 sous dérogation limitée (2026-12-18)

- PR #7 sur main a694bdb, candidat applicatif ea335be, suivi 13a01b6. À la demande explicite de clôture et de fusion sous réserves, le mainteneur répond « clôture le lot 7 ». Accord limité aux SKIP restants et à la recette M05 non confirmée. Seule la documentation change après le candidat. VERSION 0.6.9 et schéma 1 conservés.
- Gate 77 sur les deux environnements. Clôture documentaire, ./scripts/test.sh PASS (175 Python, 55 JS, Bash, AST/JSON et 149 SVG). [Preuves croisées](docs/VALIDATION.txt). Pour lever les réserves, rejouer ./scripts/test-release.sh et la [recette M05](docs/QA.md) sur cible compatible en relevant le SHA. Aucune validation individuelle supplémentaire déduite.
- La dérogation expire à la fusion. Aucun lot suivant engagé. Retour arrière par revert du commit de fusion de la PR #7 avec premier parent, sans migration.

## Lot 7 — retour de qualification sur poste (2026-12-18)

- PR #7, candidat distant ea335be sur main a694bdb. SHA local absent de l’extrait transmis. Le mainteneur rapporte lint, composants et écriture INI PASS. Gate 77, hors interface SKIP sans motif précisé et smoke SKIP sans sway ni swaymsg. Voir [preuves](docs/VALIDATION.txt).
- Suivi documentaire, ./scripts/test.sh PASS dans le conteneur (175 Python, 55 JS, Bash, AST/JSON, 149 SVG). Qt non relancé. Version 0.6.9 inchangée. Confirmer le SHA essayé et les résultats de la [recette M05](docs/QA.md), puis lever les SKIP ou obtenir une décision finale explicite. La dérogation préalable ne couvre pas la fusion. PR en brouillon. Retour arrière par maintien de main ou revert du suivi sans migration.

## Lot 7 — M05 en qualification avant fusion (2026-12-18)

- PR #7 sur feature/lot7-services après 5161dc7, main a694bdb, VERSION 0.6.9 et schéma 1 conservés. Gate préalable répété sur 5161dc7, code 77. Dérogation du mainteneur limitée au développement QML sur branche, consignée dans le registre ci-dessous.
- Le lecteur reçoit une intention requestLive. Les vues utilisent les décisions du service. L’alias historique stateWorker reste compatible. Perte et remplacement du service testés sur doubles, lecture hors page indépendante. Aucun nouveau processus, stockage ou changement de compte. Les assertions portant sur les anciens accès au processus suivent les nouvelles capacités et conservent les refus et les contrôles d’identité.
- [Preuves](docs/VALIDATION.txt). Avant fusion, rejouer ./scripts/test-release.sh sur le SHA de la PR et exécuter la [recette M05](docs/QA.md). Aucun PASS runtime ou matériel dans le conteneur. Dérogation préalable sans effet sur la qualification finale. PR en brouillon. Retour arrière par maintien de main ou revert du changement sur la branche, sans migration.

## Lot 7 — M05 partiel sur branche (2026-12-17)

- Base main a694bdb56599c341fce2679b7fae365dee2f8d8e8b73ee7b472d9a8f3dd45a6f, branche feature/lot7-services. Clone HTTPS indisponible (certificat), copie API GitHub vérifiée, 536 fichiers et modes, arbre b57abaa1f7bbc617bc67905db8e745914e0381769eeabcf10a6df331a75a077f. VERSION 0.6.9 et schéma 1 conservés.
- Gate préalable 77. Aucune dérogation active. Corrections ciblées des refus, des réponses invalides et de la désactivation, contrôles M02 et tests M05. Aucun déplacement de responsabilités QML. Les accès historiques au worker restent en place. Avant réduction structurelle de ces accès, obtenir un gate préalable 0 ou une dérogation spécifique.
- [Résultats](docs/VALIDATION.txt) et [recette avant fusion](docs/QA.md). Rejouer le gate sur le SHA de la PR et consigner les observations réelles. Brouillon, sans fusion ni clôture. Retour arrière par maintien de main ou revert du changement, sans migration.

## Lot 6 — clôture M04 sous dérogation limitée (2026-12-17)

- PR #6, candidat distant 8f6af16 sur main b292eb0. Le mainteneur accepte explicitement les SKIP restants et la recette M04 non confirmée et autorise la fusion. Seuls les documents de clôture changent après le candidat. VERSION 0.6.9 et schéma 1 conservés.
- Poste mainteneur après correction du lanceur, SHA local non communiqué. FileView, deux instances, disque et relance PASS. Lint, composants et INI disque PASS. Gate 77, voir [preuves](docs/VALIDATION.txt). Pour lever le risque résiduel, rejouer le gate et la [recette M04](docs/QA.md) sur copie privée.
- La dérogation expire à la fusion et ne s’applique à aucun autre lot. Retour arrière par revert de l’intégration de la PR #6. Arrêter le shell et restaurer la copie compatible sauvegardée avant essai. Conserver séparément le JSON enrichi, une ancienne version peut supprimer ses champs supplémentaires.

## Lot 6 — correction du lanceur M04 (2026-12-17)

- PR #6, après b6cbe96. Poste mainteneur, SHA local non communiqué. FAIL de la phase write avant instanciation du store. Le point d’entrée sous tests/fixtures plaçait core hors de la racine Quickshell. Avertissement de versions Qt distinct, sans crash établi.
- [Point d’entrée M04](store-m04.qml) déplacé à la racine, import local de core. Dashboard temporaire et assertions conservés. Aucun changement de production. Régression simulée en échec avant correction puis PASS. Core et hors interface PASS, gate 77, [preuves](docs/VALIDATION.txt).
- Rejouer `python3 scripts/test-store.py` sur le nouveau SHA, puis le gate et la [recette M04](docs/QA.md). Aucune validation FileView acquise. PR en brouillon. Retour arrière du lanceur par revert du correctif sans migration.

## Lot 6 — M04 en qualification sur branche (2026-12-17)

- PR #6, `feature/lot6-parametres` après 03542c6 sur main b292eb0. VERSION 0.6.9 conservée. Gate préalable répété sur la préparation, 77 sans échec. Dérogation limitée du mainteneur consignée dans le registre ci-dessous.
- [DashboardStore](core/DashboardStore.qml) conserve les données opaques en mémoire hors des rôles et les restitue au snapshot. API locale par wid et kind, contrôle de révision après validation. Aucun changement de catalogue, schéma, aperçu, service ou INI. Pas de nouveau réglage métier. Un kind absent bloque toujours l’écriture. [Contrat et limites](docs/contracts/dashboard-schema.md).
- [Preuves](docs/VALIDATION.txt). Ciblés et suite hors interface PASS, gate strict 77. [Régression](tests/test_store_settings.js) sur fonctions réelles du store avec modèles JS et disque temporaire. Test audio adapté par initialisation du nouvel état de la doublure, sans changement des assertions. Contrôle FileView distinct SKIP.
- Reprendre sur le SHA de la PR avec `python3 scripts/test-store.py`, `./scripts/test-release.sh` et la [recette M04](docs/QA.md). Aucune dispense finale. PR en brouillon, pas de fusion. Retour arrière par maintien de main ou revert de l’intégration. Arrêter le shell et restaurer le JSON compatible sauvegardé avant essai. Conserver séparément le fichier enrichi car une ancienne version peut perdre les champs supplémentaires.

## Lot 6 — préparation M04 hors QML (2026-12-17)

- Branche `feature/lot6-parametres` sur main `b292eb0c20308aaa5442f003dfa96bce566ee99e0b6a20db70863d2b378687eb`, arbre vérifié `252c50c7694fd5d0c7dae90b7042cac0df1d87b4a37c8708e06497cb8c279fde`. Dernière référence acceptée 0.6.9 conservée.
- [Façade Layout](core/Layout.js), conservation des champs opaques par identité, réglages versionnés à validation locale, [fixture](tests/fixtures/dashboard-m04.json) et tests JS sur disque temporaire. Aucun kind ajouté, aucune migration, aucune modification du store ou des données utilisateur. Le chemin de sauvegarde actuel ne protège pas encore ces champs. Ne pas essayer la fixture enrichie sur des données réelles.
- [Preuves](docs/VALIDATION.txt). Core et suite hors interface PASS, gate préalable et final 77. Dérogation du lot 5 expirée. Aucun PASS Qt, INI ou Quickshell. PR partielle sans fusion.
- Reprendre après gate préalable 0 sur environnement compatible ou dérogation explicite applicable. Raccorder lecture et snapshot au store unique, vérifier ready, révision, wid et kind avant publication, tester refus et sauvegarde avec le vrai code du store, puis effectuer la [recette M04](docs/QA.md). Retour arrière par maintien de main ou revert de la préparation, sans migration.

## Lot 5 — clôture M03 sous dérogation (2026-12-17)

- PR #5, candidat 90b881b sur main 72ad968. Le mainteneur accepte explicitement les SKIP restants et la recette M03 non confirmée et autorise la fusion. Seuls les documents de clôture changent après le candidat. VERSION 0.6.9 conservée.
- [Preuves croisées](docs/VALIDATION.txt) partielles, gate 77. Aucun PASS individuel déduit pour StudioTabs ou le focus. Pour lever le risque résiduel, rejouer le gate complet et la [recette M03](docs/QA.md) avec et sans fixture.
- Dérogation expirant à la fusion. Aucun lot suivant engagé. Retour arrière par revert de l’intégration de la PR #5 sans migration.

## Lot 5 — Studio M03 en qualification (2026-12-17)

- Branche `feature/lot5-studio` sur main `72ad96835566af0977ec5f038365a677f35f5fef4bf34ba6cc2c25227c5f5133`. Clone HTTPS indisponible, récupération par API GitHub, 524 blobs et modes vérifiés, arbre `1c9bbeec6156c5bb743bfa8549e0a5d7e9241da4a44b688fd497f8ca2bf18d2e`. Référence 0.6.9 conservée.
- Sélection des quatre natifs par ID et conservation de leur cycle. Registre M01 lu une fois à la première ouverture, nouvelles vues autonomes montées à la demande puis conservées. [Contrat et limites](plugins/README.md). Aucun changement de schéma, store, aperçu, service ou Deck. Les assertions historiques par index passent à l’ID, avec index contradictoires, onglet supplémentaire et conservation des contrôles de géométrie native.
- Dérogation préalable du mainteneur limitée au développement sur branche, voir registre. [Contrôles](docs/VALIDATION.txt) hors interface PASS, gate strict 77. Aucune qualification Qt ou matérielle acquise. Reprendre sur le SHA de la PR avec la [recette M03](docs/QA.md), en particulier découverte Quickshell, chargement, focus, saisie, zoom, défilement et passivité. Pas de fusion. Retour arrière par conservation de main ou revert du commit sans migration.

## Lot 4 — clôture M02 sous dérogation (2026-12-17)

- PR #4, candidat e0589de sur main 1db99d2. Accord explicite du mainteneur pour clôturer et fusionner sous dérogation limitée. Seuls les documents changent après ce candidat. VERSION 0.6.9 conservée.
- Hôte Deck par injection en mémoire, fixture hors production. Aucun kind persistant ajouté. [Preuves et limites](docs/VALIDATION.txt) conservées, gate 77 et recette Deck non confirmée. Rejouer M02 sur environnement compatible pour lever le risque résiduel.
- Lot 5 M03 à engager depuis main après fusion. Nouveau gate préalable requis avant refactoring QML, aucune dérogation reconduite. Retour arrière par revert du commit de fusion avec premier parent, sans migration.

## Lot 4 — hôte M02 sur branche (2026-12-17)

- PR #4 en brouillon, suite de 5dd34cf, VERSION 0.6.9. Gate préalable répété sur cette base, code 77. Dérogation préalable du mainteneur limitée au développement QML sur branche, voir registre ci-dessous.
- [Contrat](docs/contracts/widget-interface.md) et fixture en mémoire. Aucun changement de shell.qml, Studio, schéma, services ou Waveform. Pas de découverte automatique ni de persistance. Risque résiduel sur le cycle du Loader et les gestes, à contrôler sur Qt réel.
- Ciblés et hors interface PASS, gate 77, voir [preuves](docs/VALIDATION.txt). Reprendre par la [recette](docs/QA.md) sur poste compatible avant toute fusion. Retour arrière par maintien de main ou revert du changement sur branche sans migration.

## Lot 4 — préparation M02, partielle (2026-12-17)

- Branche `feature/lot4-widget-host`, base main `1db99d25373834c3908a3422f3269db5ee3c5b2d828c5a32706140909a22735b`, tree vérifié `50bbd90265e0b1b259552844326dabbaa405e0021c3697a70b41753954c9d212`. VERSION 0.6.9. Gate préalable `./scripts/test-release.sh` sur base propre, répété après redémarrage, code 77. Hors interface PASS, lint Qt 6 non confirmé, cible qmltestrunner absente, smoke sans quickshell/sway/swaymsg. Dérogation du lot 3 expirée.
- [Résolution JS](widgets/WidgetContribution.js) et [régression M01 vers M02](tests/test_widget_contribution.js) sans branchement runtime. Vérification du chemin de vue, aperçu explicite, contexte isolé par wid et refus des capacités non disponibles. Le test utilise le vrai registre Python sur deux dossiers temporaires. Premier ciblé en échec car /tmp absent dans le conteneur, corrigé via TemporaryDirectory Python sans suppression d’assertion.
- HOME/XDG isolés, suites ciblées core, navigation et drawer PASS (0). Suite globale PASS (173 Python, 52 JS, Bash/AST/JSON/149 SVG). Aucun PASS Qt ou matériel. Aucun changement de QML, persistance, services ou Waveform.
- Reprise après gate préalable 0 ou dérogation explicite applicable. Le montage générique et ses tests Qt restent à réaliser. Préserver notamment les accès historiques à twitchView, la continuité hors page, le tiroir et le garde de schéma 1. Pas de fusion. Retour arrière par maintien de main ou revert de la préparation sans migration.

## Lot 3 — clôture du registre M01 (2026-12-16)

- Le mainteneur a explicitement accepté la dérogation pour le lot 3 sur le candidat `db63604` de la PR #3, base `main` `a5efbcf`. Seuls les documents de clôture changent après ce retour. VERSION 0.6.9 conservée.
- Poste utilisateur, résultat communiqué sur `db63604` : lint et composants PASS, smoke SKIP, hors interface SKIP (77), Qt/Quickshell SKIP (77), gate 77. Motifs et décompte détaillé du poste non fournis. Aucun PASS individuel déduit pour l’INI ou le matériel.
- Conteneur sur le candidat : commande du registre, ciblé Core et suite hors interface PASS (0). Les preuves précédentes couvrent 173 tests Python, 51 suites JS et les contrôles complémentaires M01. Le smoke reste sans couverture dans les deux environnements. Voir [validation](docs/VALIDATION.txt).
- Le gate reste à 77. La dérogation couvre les SKIP résiduels pour cette seule intégration et expire à la clôture. Aucun changement de QML, de données utilisateur ou de Waveform. Lot 4 non engagé. Un refactoring QML exige un gate préalable compatible 0 ou une nouvelle dérogation explicite applicable.
- Retour arrière par revert du commit de fusion de la PR #3 en conservant le premier parent, sans migration.

## Lot 3 — qualification du registre M01 (2026-12-16)

- PR #3, branche `feature/lot3-registre`, candidat `46ad21e7329fa541cb64cc9cc6a1a1a8335adf16d0100b3585e5d5461f3da696`. Arbre local identique au distant. Base main a5efbcf, VERSION 0.6.9. Seules les preuves documentaires sont ajoutées après qualification.
- `python3 core/plugin_registry.py` et `./scripts/test-module.sh core` PASS (0), dont 13 tests M01. Vérifications complémentaires ponctuelles sur fichiers temporaires hors dépôt, sans exécuter de vue : exemple de plugins/README.md accepté, égalité des 118 kinds avec tests/helpers/layout.js, 512 graphes dirigés sur trois extensions (boucles incluses) avec une quatrième indépendante. Pour chaque graphe, ensemble accepté comparé à la clôture obtenue par ajouts successifs des extensions dont les dépendances sont satisfaites, autres entrées rejetées et dépendances placées avant leurs consommateurs. Même sortie sur le graphe complet avec PYTHONHASHSEED de 0 à 4.
- Gate strict 77 sans FAIL, détails dans [VALIDATION](docs/VALIDATION.txt). Critères hors interface du registre satisfaits. Qualification globale partielle, PR en brouillon sans fusion. Aucune dérogation active. Reprise avec `./scripts/test-release.sh` sur poste compatible et relevé des résultats lint, composants/INI et smoke. Aucun changement de données, branche Waveform ou lot 4. Retour arrière par conservation de main.

## Lot 3 — registre des extensions hors ligne (2026-12-16)

- Branche `feature/lot3-registre` sur `main` a5efbcf1850a454cca098fb11cbec8e5146a3841b890f3bb75be18e9033220bd, tree distant et copie de travail concordants avant reprise. Référence acceptée 0.6.9 conservée. Candidat en validation, sans fusion ni nouvelle dérogation.
- [Manifeste API 1 et registre](plugins/README.md) dans [Core](core/plugin_registry.py), uniquement bibliothèque standard Python. Découverte explicite sans QML, tri déterministe, validation stricte, collisions rejetées en bloc, propagation aux dépendants. Les liens symboliques sont interdits même internes. Les quatre identités d’onglets sont réservées. Extraction des kinds liée au format actuel du catalogue JS, parité des 118 valeurs vérifiée avec le helper JS. Le dépôt ne contient aucune extension active.
- Tests sur HOME/XDG isolés. Base `./scripts/test.sh` PASS (160 Python, 51 JS). Premier ciblé FAIL sur le paramètre name du helper de fixture, renommé sans toucher aux assertions. `./scripts/test-module.sh core` PASS (0), dont 13 tests M01. CLI du dépôt PASS (0), registre vide. Gate `./scripts/test-release.sh` 77, hors interface PASS (173 Python, 51 JS, Bash/AST/JSON/149 SVG), lint SKIP (Qt 6 non confirmé), composants/INI SKIP (cible qtchooser absente), smoke SKIP (quickshell/sway/swaymsg absents). Aucun FAIL final ou PASS matériel. Pas de recette utilisateur relancée.
- Reprise sur la PR du lot 3 pour intégration après qualification applicable. Relancer le gate sur environnement compatible pour lever les SKIP. Dérogation du lot 1 expirée. Aucune modification du dashboard, des hôtes, services, données, VERSION ou branche Waveform. Aucune implémentation du lot 4. Retour arrière par maintien de main ou revert du commit après intégration, sans migration.

## Lot 2 — définition de l’architecture modulaire (2026-12-16)

- Base distante exclusive : `main` `722bcdbf299d1dfe84f5e2bfff5de9ee7746610af5a301e2bfa66bd66713e096` ; tree `96e6e7a3081364441c473ce7c8647a7e8a3b86224f3bd1aeb1caefda12e352d8`, VERSION et dernière référence acceptée **0.6.9**. Clone HTTPS direct indisponible (certificat du conteneur), sans contournement TLS ; récupération par l’API GitHub de chaque blob et mode des 514 fichiers, empreintes SHA-256 individuelles et arbre local reconstruits identiques au distant. Copie propre avant modification, origin vérifié. Aucun autre dépôt source, aucune modification utilisateur écrasée.
- Lot 2 strictement documentaire : [architecture cible](docs/ARCHITECTURE_TARGET.md) cartographie le code actuel, explicite les flux et responsabilités, 6 décisions A2-D1 à A2-D6, les couplages et risques ; [contrats M01–M06](docs/contracts/modular-boundaries.md) définissent registre/identités, Deck/widget, Studio, persistance, services et backend/design. Matrice de critères observables et tests existants à préserver par lot futur ; contrats de conception, non API déjà implémentée. Contextes, index, roadmap, QA et changelog synchronisés ; exigences fonctionnelles et preuves du lot 1 inchangées.
- Risque prioritaire : kind non reconnu (incident `audio_waveform` du lot 1) → chargement du défaut et autosave suspendu. Les champs inconnus ne sont pas garantis au round-trip actuel : conserver ce garde, ne pas exposer de nouveau kind persistant retirable avant qualification de la conservation/représentation de secours. Ne pas assouplir la validation ni migrer les données au lot 3. Autres risques : dépendances larges `root`/`canvas`/`win`/`page`, dépendances spécifiques au lecteur dans l’hôte, activation et identité lors des transitions, effets de bord en aperçu ; maîtrise explicitée dans les contrats.
- Choix : monolithe modulaire Qt/QML/Quickshell/JS/Python ; contextes bornés et services existants (pas de bus/SDK universel), coexistence historique, persistance unique par domaine, aucune dépendance nouvelle. Aucun code/rôle/test/script/ressource/donnée utilisateur ni VERSION modifié, aucun manifeste/registre ou refactoring. PR #1 Waveform distincte, ouverte et non fusionnée (tête `cb9f9896cbe1bd3fca7a3d7d26c3dbf3ab8d269be84962ce49e413a7fe7d2d8c`). La référence 0.6.9 et la qualification 0.7.0 distincte demeurent inchangées.

| Contrôle | Résultat dans le conteneur |
|---|---|
| `./scripts/test.sh` sur base reconstruite | PASS (0) : 160 Python, 51 suites JavaScript, Bash/AST/JSON/149 SVG ; passage de référence sur HOME/XDG privés explicites. |
| `./scripts/test.sh` sur livraison documentaire | PASS (0) : mêmes 160 Python, 51 suites JS, Bash/AST/JSON/149 SVG. Aucun test modifié. |
| Revue documentaire et intégrité Git | PASS : 184 liens locaux (chemins et ancres), références sources/tests, inventaire M01–M06 et critères, 6 décisions, `git diff --check` ; seuls 14 Markdown changés, tous les blobs et modes hors périmètre documentaire identiques, VERSION 0.6.9. |
| Lint, Qt Quick Test / INI, smoke Quickshell, recette R01–R10, gate strict | Non relancés : livraison exclusivement documentaire selon RELEASE, aucune qualification runtime supplémentaire. Gate 77 du lot 1 conservé comme historique ; dérogation expirée. |

- Clôture lot 2 **documentaire seulement** ; aucune nouvelle dérogation, aucun PASS CI/runtime revendiqué. Publication : commit atomique documentaire sur `main` non protégée, sans force et sous contrôle du SHA de base attendu ; le commit portant cette entrée identifie la livraison. L’historique Git fait foi pour le SHA final ; contrôler tête, tree et éventuelle CI après publication. Retour arrière : revert du seul commit documentaire (base 722bcdb), aucune migration ni restauration des données nécessaire.
- Reprise sur demande uniquement : lot 3, contrat M01 (formats et validation du registre), sans câblage runtime, système de persistance générique ni extraction QML. Avant tout refactoring QML, obtenir un gate préalable compatible 0 sur l’état concerné ou une nouvelle dérogation explicite strictement applicable. Les lots 3+ et Waveform restent distincts et non engagés ; reprise ciblée par extension pas encore activée.


## Lot 1 — clôture 0.6.9 sur validations cumulées (2026-12-16)

- Base : `main` `89379c50e23e3fdb8b5ca9d50a815a5aaa111f1544881b2d889d9747fd7e16b0` ; candidat PR #2 `fix/lot1-qualification-favoris` `17ed7306a0bce1d324eb7fe813507f56a42ec76ee24e08dfba35ddff83fc1d3d` (tree `60bcc1074196aa19ef2bca1c73b263743bdca9e2103731fd6b39881d53bd8091`). Têtes distantes et arbre propre vérifiés. VERSION porté à 0.6.9 pour clôture ; seuls VERSION et documents changent par rapport au candidat testé (exigences et IDs inchangés, statuts actualisés). VERSION n'est lu que par les scripts QA, pas le runtime. Les correctifs applicatifs de la PR #2 restent identiques au commit d3998a8 ; aucune nouvelle qualification runtime revendiquée après la recette, car aucun code exécutable ni ressource n'a changé.
- Décision : après la validation globale « La recette R01 à R10 est validée », le mainteneur répond « on continue » à la demande explicite d'accepter les SKIP restants par dérogation QA limitée au lot 1. Accord de poursuivre la clôture 0.6.9 dans ces conditions, enregistré sans étendre sa portée : JavaScript non exécuté sur le poste (Node absent lors du passage précédent, détail du dernier SKIP hors interface non communiqué) mais exécuté dans le conteneur ; smoke Quickshell non exécuté faute de sway/swaymsg sur le poste et de quickshell/sway/swaymsg ici. Deux SKIP Qt rapportés, audio matériel au journal précédent ; détail du dernier passage non réaffiché, aucun PASS matériel individuel. La dérogation expire à la clôture, n'autorise aucun futur gate partiel pour un refactoring QML, ne convertit aucun SKIP en PASS.
- Recette fonctionnelle : R01–R10 acceptée globalement par l'utilisateur, sur configuration privée compatible sans Waveform ; SHA local et résultats individuels non communiqués. Le code de qualification est identifié par la branche distante et les commits ci-dessous, pas par un SHA local inventé. Aucune migration ni modification du dashboard réel ; conserver l'original contenant `audio_waveform`.
- Stabilisation lot 1 : baseline et dépendances établies ; harnais Qt corrigé, inspecteur des préférences par wid, libération à la destruction et fixtures Qt corrigés, régressions et contrôles disponibles réussis. Le périmètre des corrections constatées est traité. La livraison 0.7.0 (recette complète distincte) n'est pas déclarée achevée ; aucun lot 2 ni refactoring structurel commencé.

| Contrôle | Poste utilisateur (avant changement de VERSION) | Conteneur, gate final VERSION 0.6.9 |
|---|---|---|
| Hors interface | SKIP (77), Node absent au journal précédent | PASS (0) : 160 Python, 51 scripts JS, Bash/AST/JSON/149 SVG |
| Lint Qt 6 | PASS rapporté | SKIP : Qt 6 non confirmé |
| Composants Qt / INI | PASS rapporté : 75 PASS, 0 FAIL, 2 SKIP ; INI disque PASS | SKIP : cible qmltestrunner qtchooser absente |
| Smoke Quickshell | SKIP : sway/swaymsg absents | SKIP : quickshell/sway/swaymsg absents |
| Gate strict `./scripts/test-release.sh` | SKIP (77) | SKIP (77), aucun FAIL |
| Recette réelle R01–R10 | Acceptation globale communiquée | Non relancée |

- Clôture lot 1 acceptée sur ces preuves cumulées avec dérogation limitée : **gate 77, jamais gate 0**. Pas de nouveau PASS runtime, matériel ou CI ; aucune exécution sur compte réel dans le conteneur. Statut de la branche et PR à vérifier à la publication ; pas de tag/release GitHub annoncé. PR #1 Waveform reste distincte et ouverte, tête `cb9f9896cbe1bd3fca7a3d7d26c3dbf3ab8d269be84962ce49e413a7fe7d2d8c`.
- Reprise : prochaine intervention seulement sur demande ; avant tout refactoring QML, gate compatible 0 ou nouvelle dérogation explicite. Retour arrière Git : revert ciblé de l'intégration PR #2 (base main ci-dessus), sans réécriture ; sauvegarder dashboard, INI et favoris avant changement de version, réutiliser la configuration compatible ou restaurer une copie sauvegardée si nécessaire. Aucune migration bloquante.

## Lot 1 — recette fonctionnelle acceptée par l'utilisateur (2026-12-16)

- Retour explicite : « La recette R01 à R10 est validée. » Acceptation globale des dix scénarios de recette 0.6.9 sur la branche de qualification, après rétablissement du dashboard sur la copie compatible sans Waveform. Pas de journal individuel ni de SHA local fourni ; tête distante vérifiée avant ce suivi : `e9dabdfba1c5d687a97ebb4143a55e46d212ea349c0f06a2dd559ec31f14df72`, fichiers applicatifs identiques au correctif `d3998a8faeb1c25f721470c2ff7117a84a6f247c88e16377c454690b48aba269`. Aucun résultat individuel matériel supplémentaire déduit.
- Preuves cumulées : suite hors interface PASS dans le conteneur ; lint, composants (75 PASS, 0 FAIL, 2 SKIP) et INI disque PASS rapportés sur le poste. Gate utilisateur 77 : hors interface SKIP (Node absent lors du passage précédent), smoke SKIP (sway/swaymsg absents). Le gate strict n'a pas retourné 0 ; l'acceptation fonctionnelle ne vaut pas dérogation implicite.
- Reste à obtenir le gate 0 compatible ou une décision explicite et limitée sur les contrôles non exécutés avant clôture. VERSION 0.6.8 conservée, PR #2 non fusionnée, lot 1 ouvert ; Waveform et lots suivants inchangés. Suivi documentaire seulement, suite globale relancée PASS (0) : 160 Python, 51 scripts JS, Bash/AST/JSON/149 SVG ; aucun nouveau test runtime.

## Lot 1 — reprise du dashboard de recette (2026-12-16)

- Retour utilisateur : Deck et Studio vides sur `fix/lot1-qualification-favoris` avec une configuration issue de Waveform. Fichier original intact et lisible (schéma 1, 7 pages, 33 widgets dont un `audio_waveform` ; sauvegarde plus ancienne disponible). `LayoutValidation.validate` rejette un kind absent du catalogue ; `DashboardStore.load` présente le défaut vide et suspend la sauvegarde. Le catalogue de la PR #2 ne contient volontairement pas Waveform (PR #1 distincte). Aucun changement du chemin de configuration par le correctif.
- Solution de recette : copie privée du JSON courant (seul le widget `audio_waveform` écarté de la copie : 7 pages, 32 widgets attendus) et de `studio.ini`, lancement explicite avec `EDGE_STUDIO_CONFIG` vers cette copie. L'utilisateur confirme que le lancement a retrouvé son dashboard. Pas de restauration de la sauvegarde ancienne, de modification de l'original, de migration automatique ou de fusion Waveform. Les données globales Twitch/audio restent partagées et nécessitent une sauvegarde avant mutations de recette.
- Reprise : continuer la recette réelle de `docs/QA.md` sur la copie compatible ; ne pas assimiler le démarrage retrouvé à la validation complète. PR #2 reste ouverte ; gate 77 et recette restante, aucun PASS nouveau sur le matériel ni dérogation. Suivi exclusivement documentaire ; suite hors interface PASS (160 Python, 51 JS, Bash/AST/JSON/149 SVG), code et modes inchangés, VERSION 0.6.8 conservée.

## Lot 1 — retour QA utilisateur après correctif (2026-12-16)

- PR #2 en cours, branche `fix/lot1-qualification-favoris` affichée dans le terminal utilisateur ; tête distante vérifiée `d3998a8faeb1c25f721470c2ff7117a84a6f247c88e16377c454690b48aba269` (tree `55099e661804388093c2663e3750d6ceca29f2c5af8f3056558372efedb6dcc3`). SHA et état de travail locaux utilisateur non inclus dans l'extrait ; provenance par branche rapportée, pas de preuve individuelle de SHA local. Aucun changement de code dans ce suivi documentaire.
- `python3 scripts/test-qml.py components` puis gate complet rapportés réussis pour les composants sur le poste : **75 PASS / 0 FAIL / 2 SKIP** (audio réel dans le journal précédent ; détails des SKIP non réaffichés), 2152 ms au gate ; `Studio INI: PASS (ecriture sur disque)` confirmé, lint PASS. Le FAIL de l'inspecteur Studio n'est plus présent. L'extrait ne permet pas de confirmer l'absence de tous les warnings. Aucun PASS matériel.
- Gate utilisateur `./scripts/test-release.sh` : hors interface SKIP (77), Qt/Quickshell SKIP (77), lint PASS, composants PASS, smoke SKIP (sway/swaymsg absents), code global **77**, zéro étape FAIL rapportée. Le détail hors interface du nouveau passage n'est pas communiqué ; Node absent dans le journal précédent. Suite hors interface déjà PASS dans le conteneur sur le correctif (160 Python, 51 JS, Bash/AST/JSON/149 SVG). Ces preuves croisées ne constituent pas un gate 0. Suite globale relancée sur le suivi exclusivement documentaire : PASS (0), mêmes 160 Python et 51 JS ; Qt non relancé dans le conteneur, aucun nouveau PASS runtime.
- Lot 1 reste ouvert : recette réelle 0.6.9 de `docs/QA.md` (préférences par wid, groupes, drag tactile/souris, lecture/import, aperçu passif, persistance après relance) et gate complet sur environnement compatible restent à qualifier. Aucun accord de dérogation nouveau, pas de fusion/stable, aucune extraction QML ; VERSION 0.6.8 conservée. Retour arrière : conserver `main` ou revert ciblé, aucune migration.

## Lot 1 — correction ciblée après retour QA Qt 6.12.1 (2026-12-16)

- Base distante vérifiée : `main` `89379c50e23e3fdb8b5ca9d50a815a5aaa111f1544881b2d889d9747fd7e16b0`, VERSION 0.6.8, candidat 0.6.9. Branche de qualification `fix/lot1-qualification-favoris`, pas de fusion avant revalidation. Journal utilisateur du 16 décembre : VERSION 0.6.8, 160 Python, SHA non affiché (cohérent avec la base, à confirmer au prochain essai). Aucun journal privé ni chemin personnel livré.
- Sur poste utilisateur, Python 3.14.10 : 160 PASS ; Bash et AST/JSON/149 SVG PASS ; JS SKIP (Node absent), hors interface 77. Qt 6.12.1 : lint PASS malgré 1473 warnings ; composants FAIL (74 PASS, 1 FAIL, 2 SKIP audio matériel). `StudioPreferencesRuntime::test_ini_roundtrip` PASS, mais le contrôle indépendant du fichier INI par le lanceur n'a pas été atteint. Smoke SKIP (sway/swaymsg absents) ; gate FAIL (1). Aucun nouveau PASS matériel. Les warnings lint ne sont pas assimilés à des régressions runtime ni supprimés globalement.
- Défaut bloquant : `StudioFavoritePropertiesRuntime::test_independent_preferences`, index réel 0 au lieu de 2 ; `PreferenceChoice.onActivated` relisait `currentIndex` au lieu du paramètre du signal (le test émet `activated(2)`). Correctif : consommer l'index transmis, rejeter les indices hors limites et garder la mutation via DashboardStore par wid. Régression Qt conservée et renforcée ; simulation JS du vrai gestionnaire avec index courant encore à 0, choix 2 et indices invalides. F11.17/F11.21/F11.24 et valeurs par défaut inchangés.
- Autres diagnostics runtime du journal : `Unable to assign [undefined] to QColor` dans `FavoriteField` (fixture incomplète sans rôle bg, remplacée par les palettes existantes Catalog/StudioPalette), `TypeError` sur `detach` lors de la destruction du contrôleur/widget (service déjà indisponible). Garde ciblée à la destruction seulement ; les désinscriptions réelles et la libération d'une requête du gestionnaire restent testées sur un service vivant. Les tests QML ciblés renforcés échouent sur les warnings runtime concernés. Pas de modification du thème applicatif, ni changement de service, schéma, OAuth, lecture, collecte ou contrat ; aucune extraction QML ni correction du lint historique en masse.
- Conteneur sur correctif : simulation de l'activation, ciblés Twitch/Studio/Design PASS (0), suite hors interface PASS (160 Python, 51 JS, Bash/AST/JSON/149 SVG). Gate 77 : lint, composants/INI et smoke SKIP (Qt 6/Quickshell indisponibles). Les tests Qt modifiés ne sont donc pas exécutés ici, la correction est à confirmer sur le poste. Pas de nouvelle dérogation, pas d'installation ni accès au compte. Aucun nouveau lot, VERSION inchangée.
- Reprise sur la branche de qualification : vérifier SHA, exécuter `python3 scripts/test-qml.py components` puis `./scripts/test-release.sh` ; relever les diagnostics résiduels et la preuve INI ; effectuer la recette 0.6.9 de `docs/QA.md`. Les SKIP Node et smoke restent distincts et bloquent le gate 0 complet sans solution compatible/dérogation explicite. Retour arrière : conserver `main` ou revert du correctif après fusion, aucune migration.

## Lot 1 — sécuriser l'existant : baseline et harnais QA (2026-12-16)

- Base distante vérifiée : `main` `ad331da51e4750d503978a2c9f2fa8cc21b73509361dd3c7ba45a5c376506103` (clôture documentaire lot 0, tree `e0b2bb2c93f6efb151f2741bd2c4b6dde043a266961bae5737579402948745df`). Dernière référence acceptée 0.6.8, candidat 0.6.9 non qualifié ; stabilisation 0.7.0 non engagée au sens applicatif. PR Waveform #1 distincte, ouverte et non fusionnée. Aucun changement de code applicatif, QML, configuration, contrat, schéma, dépendance ou VERSION. Aucun lot 2+.
- Correction limitée au harnais `scripts/test-qml.py` : un `qmltestrunner` qui résout réellement vers `qtchooser`, se termine en erreur et n'émet que le diagnostic exact de cible absente est indisponible (SKIP 77). Erreurs de permission, sortie d'un vrai runner Qt 6 en échec et runner non identifié restent FAIL ; la vérification INI sur disque et les assertions existantes sont inchangées. Nouveau test de régression simulé (quatre cas). Aucun contournement du gate ni dérogation.
- Baseline de dépendances : Debian 13, utilisateur non-root, Python 3.12.16 et Node 24.24.0 disponibles, D-Bus et module websockets présents ; wrappers Qt sans exécutables réels, quickshell/sway/swaymsg, PySide6 et Streamlink absents. Cible décrite dans [INSTALLATION](docs/INSTALLATION.md) : Arch/Niri/Wayland, Qt 6 et Quickshell compatibles (Qt Multimedia 6.10+ ; Qt 6.12.1 / Quickshell 0.3.2 historiquement rapportés, à vérifier sur la cible), Qt SVG, PySide6, Streamlink, websockets ; outils de métriques facultatifs. Sway headless/swaymsg et D-Bus nécessaires au smoke, séparé du poste réel. Aucun paquet installé, aucun lancement de l'application ou accès au compte Twitch, HOME/XDG et données de tests isolés.
- Frontières existantes à préserver : `backend/favorites.py` (transactions), `native_favorites.py`/`followed_channels.py`/`favorite_profiles.py` (workers/import/profils), `TwitchFavoritesService` + `TwitchFavoritesState` (état unique), `FavoriteView.js` (projection), `TwitchFavoritesWidget`/`FavoritesPage` (liste et lecteur historique), `StudioFavoriteProperties`/`StudioWindow` (préférences/gestion explicite), `DashboardStore` + `LayoutOptions` (schéma 1, préférences par wid). Référentiel F11.11–F11.24 reste en qualification ; aucune extraction ou nouveau contrat. Les contextes et [contrats existants](docs/contracts/INDEX.md) restent applicables.

| Contrôle | Base 9405d11 | Après correction QA |
|---|---|---|
| Suite hors interface (`test.sh`, via gate) | PASS (0) : 159 Python, 51 JS, Bash/AST/JSON/149 SVG | PASS (0) : 160 Python, 51 JS, Bash/AST/JSON/149 SVG |
| Régression harnais QA (`test_qml_validation.py`) | — | PASS (0) : 18 tests (simulés) |
| Ciblés Twitch, Studio, Design | — | PASS (0) chacun ; hors interface |
| Lint Qt 6 | SKIP | SKIP : Qt 6 non confirmé |
| Composants Qt / INI | FAIL du lanceur (cible Qt absente, pas de test exécuté) | SKIP : cible Qt absente, aucun test exécuté |
| Smoke Quickshell | SKIP | SKIP : outils absents |
| Gate strict (`test-release.sh`) | FAIL (1) | SKIP (77), pas un gate 0 |
| Recette réelle 0.6.9 / Twitch | SKIP | SKIP : cible et compte de test indisponibles |

- Reprise : sur environnement compatible, exécuter `./scripts/test-release.sh` (obtenir 0, conserver résultats individuels), puis recette ciblée [QA](docs/QA.md) 0.6.9 (organisation, drag tactile/souris, thème et dimensions, préférences sur deux instances et redémarrage, gestion Studio, continuité lecteur et import). Distinguer runtime, matériel et simulations. Qualifier 0.6.9 puis traiter uniquement les défauts constatés pour la stabilisation 0.7.0 ; lot 1 reste ouvert. Sans gate compatible et sans dérogation, aucun refactoring QML. Aucun PASS CI disponible sur la base ; ne pas assimiler absence de CI à succès. Retour arrière : revert du seul commit de correction QA ; base ci-dessus, aucun rollback des données nécessaire.

## Lot 0 — clôture documentaire (2026-12-16)

- Source : `main` au commit de cadrage `9405d114725523c0a06dc976fde1b5cfd7f8f7c3c848e89ec1278ec2577f3976` (tree `7c2135eb2f0055dcf085febe94fc3d1d70c863ce55aec8cfeebe64833d96a549`), clone Git propre, origine exclusive et tête distante concordantes. Diff depuis `dd5a2f9f1004540253e6f3124b284fd27c28e119f5ebf4f3dbfdf6ded10b341e` : six Markdown, aucun changement des blobs ou modes hors documentation ; `git diff --check` PASS ; 40 liens locaux dans ces six documents (chemins et ancres) PASS. Waveform PR #1 ouverte, non fusionnée et inchangée.
- `./scripts/test.sh` via le gate exécuté sur la base : PASS (0), 159 tests Python, 51 suites JavaScript, Bash/AST/JSON/149 SVG. Lot 0 clos **sur le périmètre documentaire seulement**. Aucun nouveau PASS runtime, recette réelle ou CI ; aucune qualification 0.6.9. VERSION 0.6.8 conservée.
- Préparatif lot 1 : gate sur la base FAIL (1), suite hors interface PASS, lint SKIP (Qt 6 non confirmé), composants FAIL (le lien `/usr/bin/qmltestrunner` pointe vers `qtchooser`, dont le binaire Qt 5 cible est absent ; aucun test Qt/INI n'a tourné), smoke SKIP (quickshell, sway, swaymsg absents). Cette anomalie du lanceur, déjà observée dans les validations historiques, ne démontre ni échec ni réussite du QML. Pas de dérogation. Retour arrière documentaire : revert de la clôture ou du cadrage, aucune migration.

## Lot 0 — cadrage modularisation (2026-12-16)

- Base distante main : dd5a2f9f1004540253e6f3124b284fd27c28e119f5ebf4f3dbfdf6ded10b341e ; VERSION 0.6.8, candidat 0.6.9 non qualifié, 0.7.0 non engagé. PR #1 Waveform distincte, non fusionnée (cb9f9896cbe1bd3fca7a3d7d26c3dbf3ab8d269be84962ce49e413a7fe7d2d8c).
- Architecture cible, 17 lots, règles de reprise et index documentés ; aucun code, test, ressource ou VERSION modifié. Pas de nouvelle dérogation. Reprise ciblée conditionnée à la qualification des pilotes ; règles actuelles maintenues.
- Livraison documentaire partielle : suite globale SKIP (non exécutée dans cette session), Qt/INI/Quickshell et recette non relancés. Aucun nouveau PASS runtime ni CI. Vérification des liens et du diff distant à effectuer à la publication ; clôture définitive conditionnée aux contrôles requis. Les preuves antérieures restent inchangées.
- Suite : lot 1, qualification de l'existant et baseline avant refactoring. Retour arrière : revert du commit documentaire, aucune migration.


## Captures publiques Deck et Studio — 2026-12-13 (état courant)

- Base Git `main` : commit `f116f2a435da68f92008a83136844cb2d68fa2d290034dcb5274483f92561242`, tree distant `9e8c9ea08e2de0761c8ae8572c3e1428ef0114a930dde87f57f542c753f8b363` identique au tree local reconstruit (504 fichiers). Périmètre : publication des 9 captures WebP du mainteneur et documentation associée, sans autre dépôt.
- Cinq captures Deck et quatre Studio, conservées octet pour octet ; pseudo et chemin local visibles explicitement acceptés par le mainteneur. Les deux README présentent le dashboard et cinq autres exemples réels, la galerie contient les neuf captures avec dimensions et contexte. Commit exact du runtime non communiqué ; ces captures ne valent pas qualification globale de 0.6.9.
- `./scripts/test.sh` PASS : 159 tests Python, 51 suites JavaScript, Bash/AST/JSON/149 SVG. Aucun changement de code, tests, dépendances, VERSION ou statut de qualification ; Qt/INI/Quickshell et gate strict non relancés. Retour arrière : revert du lot documentaire, sans migration.
- Publication à vérifier sur la branche distante ; le Git CLI du conteneur ne résout pas github.com et le connecteur ne permet pas de lire directement les fichiers binaires du conteneur. Ne pas annoncer de publication avant contrôle de la tête distante.


## Vitrine publique GitHub — 2026-12-13 (état courant)

- Base distante `main` : commit `479bfcfcef63380d21e1c2edad77a31ad4a2a9b871823cd2a503e3aaa0b2a42d`. Demande utilisateur : refondre le README et commiter directement, sans confirmation intermédiaire, uniquement sur `topklean/edgedeck-studio`.
- README anglais et français, guide utilisateur, galerie de captures préparée, ancien README intégralement archivé (liens adaptés), installation par Git et maintenance documentaire actualisées. Icône existante et illustration conceptuelle réutilisées ; aucun nouveau branding ni capture runtime réelle disponible. Captures à réaliser sur le poste cible, puis intégrer selon la galerie. Aucun changement de fonctionnalité, de code, de VERSION ni de qualification ; pas de lot 0.7.0.
- Copie de travail reconstruite depuis le tree distant exact `ad97ca03667863fc556014e8cd3ba5f41a6b94b0feb6114c41333026d51efcbe` (500 fichiers). `./scripts/test.sh` PASS (0) : 159 tests Python, 51 suites JavaScript, Bash/AST/JSON/149 SVG. Contrôle de 171 liens locaux (chemins et ancres Markdown) PASS ; ancien README récupérable à l'identique après inversion du rebasage de liens. Qt/INI/Quickshell, gate strict et recette matérielle non relancés pour cette livraison documentaire. Pas de nouvelle preuve de CI ni de qualification runtime. Le conteneur ne résout pas github.com ; publication par intégration GitHub. Retour arrière : revert du commit documentaire, sans migration.

## Transition Git — 2026-12-13 (état courant)

- Demande utilisateur : travailler uniquement sur `https://github.com/topklean/edgedeck-studio.git`, source de vérité distante ; aucun autre dépôt. Accès GitHub lecture/écriture confirmé. Base `main` : commit `f67239d7826662ae9ee7e862d950292a61bfb7973d94f95065ea341c8a0672fb` ; tree `45d618eea64f28ab6bbb339e1d4c20b2cf8bc918bdac76f12fd4ae7d3f707e26` identique au tree Git SHA-256 reconstruit localement depuis les 498 fichiers de l’archive Studio favoris. Le candidat applicatif est donc déjà sur GitHub.
- Intégration de la refonte documentaire précédente et adaptation du workflow Git, sans changement du code, des tests, de VERSION ni de qualification. Pas de nouveau lot 0.7.0. Aucun tag stable. Reprise future depuis le dépôt, règles dans AGENTS et RELEASE ; ZIP facultatif.
- Le conteneur ne résout pas github.com ; les opérations distantes passent par l’intégration GitHub. Validation locale sur la copie dont le tree de base est identique au distant : `./scripts/test.sh` PASS (0), 159 tests Python, 51 suites JavaScript, Bash/AST/JSON/149 SVG. Qt/INI/Quickshell et gate strict non relancés (livraison documentaire) ; aucune nouvelle preuve runtime ni dérogation. Retour arrière documentaire : commit inverse ciblé, aucune migration.

## Refonte documentaire — 2026-12-13 (état courant)

- Base cumulative intacte : `edgedeck-studio-v0.6.9-partielle-studio-favoris.zip`. Demande utilisateur : réorganiser AGENTS et externaliser les procédures, clarifier l’autonomie, la QA, la maintenance et les exigences UI. Périmètre exclusivement documentaire ; aucun lot 0.7.0. VERSION reste 0.6.8, dernière référence acceptée ; le candidat 0.6.9 avec gestion Studio reste en qualification.
- AGENTS (67 lignes) : lectures ciblées, vrais chemins des contrats, autonomie locale encadrée, invariants, commandes, protection des assertions, règles de qualification et Definition of Done. `docs/RELEASE.md` et `docs/DOCS_GUIDE.md` centralisent les procédures ; DEVELOPMENT, DESIGN_SYSTEM, QA, FUNCTIONALITIES, README, PROJECT_CONTEXT et CHANGELOG harmonisés. Les anciens contrats, illustrations, historiques et 110 IDs fonctionnels sont conservés. Décision documentaire : patch différentiel facultatif en complément du ZIP, selon utilité/demande ; gate strict et recette applicative distincts de la livraison documentaire.
- Suite globale exécutée : premier passage FAIL (1 assertion de `test_architecture_images.py` exigeant le chemin explicite de la galerie dans AGENTS), rétablissement du chemin sans modification du test, ciblé PASS (4 tests), puis suite globale finale PASS (0) : 159 tests Python, 51 suites JavaScript, Bash, AST/JSON/149 SVG. Aucun test ni code modifié. Les tests runtime Qt/INI et smoke Quickshell ainsi que le gate strict et la recette manuelle ne sont pas relancés pour cette seule documentation ; les preuves du lot applicatif précédent restent inchangées (`docs/VALIDATION.txt` et état ci-dessous), pas de nouveau PASS runtime.
- Contrôles de livraison documentaire : chemins référencés, liens relatifs, conservation des IDs, identité octet par octet et modes des fichiers non documentaires, contenu et intégrité du ZIP. Retour arrière : reprendre l’archive entrante ou restaurer les documents modifiés ; aucune migration ou sauvegarde de données nécessaire pour ce lot documentaire.

### Registre des dérogations QA

| Décision utilisateur | Périmètre et durée | Contrôle couvert et limite | État |
|---|---|---|---|
| 2026-12-18 « La recette Devices est validée. J’accepte les SKIP résiduels pour cette fusion uniquement. » | Clôture PR #14, candidat 574d93d et suivi documentaire exclusivement. | Gate 77 : hors interface SKIP sur poste, lint/composants/INI PASS rapportés sur poste ; smoke SKIP, Qt conteneur SKIP ; recette globale sans détail ni SHA du poste. Aucun PASS individuel déduit. | Expire à la fusion du lot 13 ; aucune reconduction. |
| 2026-12-18 « Oui, j’accepte les SKIP résiduels pour cette fusion uniquement. » | Clôture PR #13, candidat f0f141c et suivi documentaire exclusivement. | Gate 77 : Qt/INI/smoke SKIP ; recette acceptée globalement sans résultats individuels ni SHA du poste. Aucun PASS runtime déduit. | Expire à la fusion du lot 12 ; aucune reconduction. |
| 2026-12-18 « Oui, dérogation préalable limitée au lot 12 sur branche » | Développement QML du pilote Audio Waveform uniquement, base main 27af06c. | Gate préalable 77, hors interface PASS, lint/composants/INI/smoke SKIP. | Expire avant intégration ; aucune dispense de qualification finale ni autorisation de fusion. |
| 2026-12-13 : autorisation explicite de poursuivre l’alpha.1 sans Sway ni swaymsg et sans validation du smoke Quickshell, malgré le gate préalable incomplet. | v0.6.8-alpha.1 uniquement, jusqu’à sa clôture ; reprise QML sur sources de ce lot. | Smoke Quickshell : SKIP accepté, jamais PASS. Autres contrôles exigés ; code 77 conservé si gate partiel. Poursuivre les travaux réalisables ; ne pas demander d’installation supplémentaire sur le poste utilisateur. | Historique, expirée pour tout lot ultérieur ; preuves détaillées ci-dessous. |
| 2026-12-16 : « on continue » en réponse à la demande d'acceptation explicite de la dérogation QA limitée au lot 1. | Clôture 0.6.9 / lot 1 uniquement, sources applicatives de la PR #2 inchangées depuis d3998a8 ; expire à la clôture. | Gate 77 : smoke Quickshell SKIP, JavaScript SKIP sur le poste mais PASS dans le conteneur ; Qt du poste et recette globale requis et rapportés, deux SKIP Qt non assimilés à PASS. | Dérogation appliquée pour cette clôture seulement ; aucune reconduction, voir l'entrée de clôture ci-dessus. |
| 2026-12-16 : « Dérogation acceptée pour le lot 3 » | Clôture de la PR #3 uniquement, candidat db63604 et suivi documentaire. | Gate 77 accepté sur preuves croisées, smoke non exécuté, hors interface SKIP sur poste et Qt SKIP dans le conteneur. | Expirée à la clôture, sans effet sur le lot 4. |
| 2026-12-17 « Dérogation préalable lot 4 acceptée » | Développement QML isolé du lot 4 uniquement. | Gate préalable 77, Qt non exécuté. | Expire avant intégration, aucune dispense de qualification ou de fusion. |
| 2026-12-17 « Oui, clôturer et fusionner sous cette dérogation limitée » | PR #4, e0589de et suivi documentaire exclusivement. | Gate 77 et recette Deck non confirmée, smoke indisponible et couvertures complémentaires partielles. Aucun PASS déduit. | Expire à la fusion du lot 4. Aucun effet sur M03. |
| 2026-12-17 « Oui, dérogation préalable limitée au lot 5 sur branche » | Développement QML M03 isolé uniquement, jusqu’à qualification. | Gate préalable 77 sans FAIL, lint, composants et smoke SKIP. | Aucune dispense de qualification ou de fusion, aucun SKIP converti. |
| 2026-12-17 Accord explicite de clôture et fusion | PR #5, 90b881b et suivi documentaire uniquement. | SKIP restants et recette M03 non confirmée acceptés. Gate 77 conservé. | Expire à la fusion, sans reconduction. |
| 2026-12-17 « J’accepte la dérogation préalable limitée au lot 6. » | Développement QML sur branche M04 uniquement. | Gate préalable 77 sans FAIL, lint, composants et smoke SKIP. | Expire avant intégration. Aucune dispense de qualification finale ni de fusion. |
| 2026-12-17 Accord explicite de clôture et fusion | PR #6, 8f6af16 et suivi documentaire uniquement. | SKIP restants et recette M04 non confirmée acceptés. Gate 77 conservé. | Expire à la fusion, sans reconduction. |
| 2026-12-17 « dérogation donnée pour le lot 7 » | Développement QML M05 sur feature/lot7-services à partir de 5161dc7 uniquement. | Gate préalable 77 sans FAIL, lint Qt 6, composants/INI et smoke indisponibles. | Expire avant intégration. Gate final et recette M05 restent exigés, aucune autorisation de fusion. |
| 2026-12-18 « go lot 9. tu as dérogation pour tout faire » | Développement et clôture du lot 9 uniquement. | Gate préalable et final 77, lint, composants/INI, smoke et montage du Lab indisponibles, recette Wayland non confirmée. Aucun PASS déduit. | Expire à la fusion du lot 9, sans reconduction. |
| 2026-12-18 « Dérogation accordée pour les SKIP restants, fusionne la PR #10 et clôture le lot 9. » | PR #10 uniquement, correctif bc44495 et suivi documentaire. | Gate 77, hors interface sur le poste et smoke Sway. Les contrôles non exécutés restent SKIP. | Expire à la fusion de la PR #10. |
| 2026-12-18 « Les trois montages sont PASS, le gate reste SKIP (77). Dérogation accordée pour les SKIP restants, fusionne la PR #11 et clôture le lot 10. » | PR #11 uniquement, candidat ecb1181 et suivi documentaire. | Gate 77, SKIP résiduels dont le détail du dernier passage sur poste n’est pas communiqué. Contrôles non exécutés et rendu Wayland non confirmés. | Expire à la fusion de la PR #11. |
| 2026-12-18 Dérogation explicite pour les SKIP restants, clôture et fusion | PR #8 uniquement, candidat 6025533 et suivi documentaire. | Gate 77, Qt 6 et Quickshell indisponibles, recette F12.09 non confirmée. Aucun PASS ajouté. | Expire à la fusion, sans reconduction. |
| 2026-12-18 « clôture le lot 7 » en réponse à la demande de clôture et fusion sous dérogation | PR #7 uniquement, ea335be et suivi documentaire. | Gate 77, SKIP résiduels et recette M05 non confirmée acceptés. Aucun PASS ajouté. | Expire à la fusion, sans reconduction. |

Les acceptations globales ne constituent pas des PASS individuels non documentés. Les contrôles et limitations du lot 1 figurent dans son entrée de clôture.

## Complément utilisateur 0.6.9 — réglages et gestion Studio (2026-12-13)

- Base cumulative : 0.6.9-partielle-correctif-ui-specifications. Demande : régler la police, le classement et la présentation depuis Studio, gérer directement les favoris/groupes depuis Studio et agrandir la fenêtre d’organisation. Aucun lot 0.7.0.
- Inspecteur `StudioFavoriteProperties` : taille de texte 12–32 px (défaut 14, décision de présentation), mode, tri, filtre, recherche, dépliage global ; édition via DashboardStore et `favoritePrefs` par wid. Les champs existants sont conservés, normalisation additive sans changement de schéma. Les lignes, titres et largeur des cellules s’adaptent.
- Dans Pages et widgets, bouton Gérer les favoris Twitch (aussi depuis l’inspecteur), fenêtre d’édition du service partagé, sans navigation ni lecteur ni inscription au collecteur de profils ; chargement local explicite si nécessaire, aucun avatar distant propre à cette vue. Préférences du gestionnaire locales à sa session. Le canvas Studio demeure passif. Les actions d’organisation, import, ajout et retrait sont celles du widget existant.
- Dimensions choisies : panneau de consultation jusqu’à 720 px, organisation jusqu’à 960 px et hauteur disponible moins 32 px ; contrôles 56 px, texte 18 px, titre 24 px, marges 16 px. Fenêtre de gestion Studio jusqu’à 1150 px et hauteur disponible moins 32 px. Dimensions logiques, bornées, à vérifier sur la cible ; boutons jumelés de réorganisation et de création/renommage.
- Gate préalable sur base : 77 (hors interface PASS, Qt/Quickshell SKIP). Tests ciblés Twitch, Studio et Design PASS ; gate final 77, hors interface PASS (159 Python, 51 suites JavaScript, Bash/AST/JSON/149 SVG). Lint Qt SKIP (qmllint absent), composants/INI SKIP (qmltestrunner absent), smoke SKIP (quickshell/sway/swaymsg absents, aucune nouvelle dérogation). Nouveau cas Qt StudioFavoritePropertiesRuntime et test de gestion sans collecte dans TwitchFavoritesWidgetRuntime non exécutés. Rendu, interactions et persistance réels restent à qualifier.
- Référentiel fonctionnel, QA, roadmap et contextes mis à jour. VERSION reste 0.6.8. Retour arrière : reprendre l’archive entrante ; aucun changement backend/favoris ou migration. Les nouveaux paramètres de police peuvent être ignorés par l’ancienne version.

## Référentiel fonctionnel (2026-12-13)

- Documentation uniquement : `docs/FUNCTIONALITIES.md` centralise les comportements, paramètres, limites, états et scénarios de recette du socle 0.6.8 et du candidat 0.6.9 corrigé. Catalogue extrait du code courant (118 types, 94 métriques). Règle de maintenance ajoutée à AGENTS.md ; README et PROJECT_CONTEXT référencent le document.
- Aucun changement applicatif, ni nouvelle qualification, ni développement 0.7.0. VERSION reste 0.6.8 ; les résultats QA ci-dessous restent ceux de la livraison UI, non réexécutés pour la documentation. Contrôles de livraison documentaire : cohérence du catalogue, liens relatifs, comparaison des fichiers à la base entrante et intégrité ZIP.

## Correctif visuel v0.6.9 — menu des favoris (2026-12-13)

- Retour utilisateur sur capture : panneau blanc Qt natif, contrôles trop petits. Correctif limité à `widgets/TwitchFavoritesWidget.qml` et tests/docs. Réutilisation de `Twitch.DeckButton`, `Design.EdgeButtonFace`, des tokens et des rôles du thème effectif ; champs, listes déroulantes (y compris les options), fonds, boutons, en-têtes de groupes, confirmations et profil minimal harmonisés. Pas de palette concurrente ni modification du lecteur historique.
- Panneau de filtres/édition centré dans l’overlay de la fenêtre, largeur cible 560 px logiques, bornée par les dimensions disponibles avec 12 px de marge ; champs et options 48 px, texte 16 px, titre 20 px, espacements 8 à 12 px. Contenu défilant indépendant du bouton Fermer ; fermeture des sous-menus avec le panneau. Le choix de 560/48/16 est une décision de présentation, à confirmer sur le poste réel. Pas de changement des opérations, données, préférences, tris, services, OAuth ou schéma. Les boutons d’en-tête de groupe restent compacts (40 px, ligne 44 px).
- Régression statique intégrée à `test_twitch_favorites_widget.js` et nouveau cas Qt `test_themed_settings_geometry` (petit widget, thème Nord puis Arctic Light, dimensions, couleurs, sélection, scroll, fermeture). Ce cas Qt est **non exécuté** ici.
- Tests ciblés Twitch et design PASS, gate final sur sources corrigées : hors interface PASS (159 Python, 51 suites JS, Bash/AST/JSON/149 SVG), Qt lint SKIP, composants/INI SKIP, smoke SKIP (outils absents), code 77. Aucun PASS runtime revendiqué. La dérogation alpha.1 ne vaut pas pour 0.6.9. VERSION reste 0.6.8. Voir recette visuelle dans docs/QA.md. Retour arrière : reprendre l’archive 0.6.9-partielle précédente, sans migration ni changement des données. Aucun travail 0.7.0.

## Reprise v0.6.9 — organisation des favoris (partielle, 2026-12-13)

- Base cumulative : 0.6.8-partielle, qualification globale déclarée OK par l'utilisateur et accord de passage à 0.6.9. VERSION porté à 0.6.8 (dernière référence acceptée). Aucun résultat détaillé Qt/smoke communiqué pour 0.6.8 ; ne pas inventer de PASS individuels. La dérogation smoke alpha.1 ne vaut pas pour 0.6.9.
- Backend : création, renommage, réorganisation et suppression de groupes (Non classés protégé, transfert sans perte), déplacements individuels/multiples avec ordre relatif, retrait multiple avec exclusions, ajout local. Commandes JSON via worker existant, transaction unique sous verrou ; projection détaillée facultative côté Python, API legacy conservée. Import paginé inchangé hors projection détaillée. Aucun nouveau scope, collecteur ou lecteur ; schéma 1 conservé.
- Widget dédié : édition intégrée via Éditer puis ⋯, sélection multiple, confirmation unique, recherche chaîne/groupe, filtres, tris, liste/grille, replis, profil hors ligne/inconnu sans lecture automatique, poignées de drag & drop en édition/tri manuel sans recherche. Réorganisation par boutons disponible aussi. Ordre strict en édition, direct prioritaire en consultation. Préférences JSON validées par DashboardStore et persistées par wid ; aperçu Studio passif. Les groupes et favoris restent globaux. Le lecteur historique et le chat ne changent pas.
- Tests : cinq nouveaux cas Python, une suite JS (tri, filtres, ordre, grille, préférences indépendantes) et un nouveau cas Qt dans TwitchFavoritesWidgetRuntime. Le premier ciblé FAIL sur le garde syntaxique des ancres groupées QML ; correction puis ciblé PASS. Gate initié avant modifications, achevé pendant les travaux : 77 ; ce n’est pas une preuve de qualification intégrale de la base. Gate final sur sources modifiées et VERSION 0.6.8 : 77, hors interface PASS. Aucun refactoring des contrôleurs/lecteur existants.

| Contrôle | Résultat dans le conteneur |
|---|---|
| `scripts/test-module.sh twitch` (dernier passage) | PASS |
| Suite `scripts/test.sh` incluse au gate final | PASS, 159 tests Python, 51 suites JavaScript, Bash, AST/JSON/149 SVG |
| Gate final strict | SKIP (77) |
| Lint QML Qt 6 | SKIP, qmllint absent |
| Composants Qt / INI | SKIP, qmltestrunner absent |
| Smoke Quickshell | SKIP, quickshell/sway/swaymsg absents ; pas de dérogation nouvelle |
| Gestes drag & drop, rendu, persistance réelle, lecteur et import sur le nouveau lot | Non exécutés |

- Clôture 0.6.9 non acquise : valider lint/composants/INI et recette réelle, notamment glisser-déposer tactile/souris, petites tailles, deux instances et redémarrage. Voir docs/QA.md. Pas de développement 0.7.0. Retour arrière : réutiliser archive 0.6.8 entrante et sauvegardes dashboard/favoris avant essai ; schéma 1 inchangé, ancienne interface ne restitue pas les nouveaux réglages de présentation. Aucun désabonnement Twitch ni changement système.

## Reprise v0.6.8 — widget dédié (partielle, 2026-12-13)

- Base : archive cumulative alpha.2, validée globalement par l'utilisateur le 2026-12-13 (import réel fonctionnel, puis « tout est validé, on peut passer à la version suivante » après recette de conservation de l'ordre et des favoris). Acceptation de la transition consignée ; `VERSION` porté à 0.6.8-alpha.2, dernière référence acceptée. Aucun détail chiffré Qt ni résultat individuel du smoke communiqué pour alpha.2 ; ne pas les déclarer PASS. La dérogation explicite alpha.1 ne vaut pas automatiquement pour les autres lots.
- Widget `twitch_favorites` (« Favoris Twitch · liste ») ajouté au catalogue, redimensionnable, plusieurs instances possibles, aucune migration du schéma 1. `favorites` (lecteur + chat historique) reste unique et inchangé. Le nouveau widget est une liste de consultation (avatar, nom, direct/hors ligne/inconnu, catégorie et audience), alimentée par `TwitchFavoritesService` existant. Métadonnées issues de la réponse Helix streams déjà lue, sans requête ni worker supplémentaire ; source officielle https://dev.twitch.tv/docs/api/reference/streams. Les valeurs absentes/invalides ne sont pas inventées.
- Seules les listes actives participent à l'activation du service commun ; destruction/désactivation les désinscrit. Studio présente le cache réel passivement, sans activation, requête d'avatar ou lecture. Les initiales remplacent les images dans l'aperçu. Le nouveau widget est exclu du tiroir pour éviter une activation implicite. Aucune refonte de contrôleur, aucune dépendance nouvelle.
- Clic explicite sur un direct confirmé : le shell cible le lecteur historique existant, utilise son action `select` et navigue vers sa page ; si absent/occupé, message local et aucune création de lecteur. La navigation suit l'acceptation de la demande, pas la confirmation du flux ; si la transaction échoue, le lecteur historique ne démarre pas. Hors ligne/inconnu : pas de lecture. L'import, l'aperçu Studio et la simple consultation ne déclenchent pas de lecture ; la reprise historique du lecteur au démarrage reste inchangée.
- Périmètre 0.6.9 non entamé : groupes, édition intégrée, recherche, tri configurable, glisser-déposer, grille et profil hors ligne. Les opérations d'import/ajout/retrait demeurent dans les réglages du lecteur existant.

| Contrôle | Résultat dans le conteneur |
|---|---|
| Gate préalable (base entrante) | 77, hors interface PASS, Qt/Quickshell SKIP |
| Tests ciblés Twitch et nouveaux tests JS/Python | PASS |
| Suite hors interface incluse au gate final | PASS, 154 Python, 50 suites JS, Bash, AST/JSON/149 SVG |
| Gate final strict | 77, SKIP Qt/Quickshell (outils absents) |
| Lint, Qt Quick Test dont TwitchFavoritesWidgetRuntime, INI | SKIP, non exécutés |
| Smoke Quickshell | SKIP, aucune dérogation nouvelle présumée |
| Recette réelle widget/Studio/lecteur | Non exécutée |

Suite autonome relancée après mise à jour de VERSION : PASS (0). Premier passage : FAIL sur deux assertions de taille de catalogue et le harnais booléen Studio ; corrigés pour tenir compte du nouveau type, puis tests relancés. Les tests statiques et simulés ne qualifient pas le rendu tactile ni le flux réel. La livraison reste partielle jusqu'aux validations du nouveau lot ; voir docs/QA.md. Retour arrière : réutiliser l'archive alpha.2 d'origine et la sauvegarde du dashboard (le nouveau type est inconnu de l'ancien catalogue) ; aucun changement du stockage favoris.


## Historique alpha.2 — état à la livraison partielle (2026-12-13)

- Base cumulative : v0.6.8-alpha.1 clôturée ; `VERSION` reste 0.6.8-alpha.1 tant que la qualification alpha.2 est incomplète. Aucun travail du lot 0.6.8 (widget dédié) ni ultérieur.
- OAuth : ajout du scope `user:read:follows` à l'autorisation interactive du compte existant via Studio → Comptes ; scopes chat conservés, statut de permission affiché. Les anciens jetons chat restent utilisables. Aucune réautorisation automatique. Import refusé si compte non vérifié, différent, occupé ou scope absent.
- Import manuel depuis les réglages Twitch existants ; worker d'état partagé, aucun nouveau collecteur ni lecture automatique. Pagination Helix (100/page), curseurs contrôlés, délai et nombre de pages bornés ; fusion après récupération complète seulement, sous verrou compte et transaction favoris. Déduplication par ID, préservation de l'ordre et des groupes, ajout dans Non classés, aucun retrait des non-suivis. Renommages par ID et sélection persistée réconciliés ; conflits rejetés atomiquement. Exclusions par ID, avec `excludedLogins` optionnel pour les identités non résolues ; ajout manuel levant l'exclusion, résolution opportuniste par le worker existant. Schéma 1 conservé. Les profils sont désormais demandés par lots de 100 au sein du worker existant. Les modifications d'import ne déclenchent pas le lecteur actif.
- Gate préalable : code 77 ; suite hors interface PASS, lint/composants/smoke SKIP (outils absents). Le lot ajoute les commandes/permissions et l'UI minimale existante, sans refactoring structurel QML. Dérogation smoke de l'alpha.1 non étendue à alpha.2.

| Contrôle | Résultat réel |
|---|---|
| `scripts/test-module.sh twitch` | PASS, runtime non couvert |
| `scripts/test.sh` | PASS, 153 tests Python, 49 suites JS, Bash, AST/JSON/149 SVG |
| `scripts/test-release.sh` final | SKIP (77), hors interface PASS, lint Qt SKIP, composants/INI SKIP, smoke Quickshell SKIP |
| OAuth/import Twitch réel | Non exécuté, aucun compte ni jeton réel utilisé |

- Critères alpha.2 : pagination, déduplication, préservation groupes/ordre, exclusions/réintégration et atomicité couverts par tests backend PASS ; synchronisation et absence de déclenchement lecteur couvertes par JS PASS ; tests QML modifiés à exécuter. Les tests de fusion simulent Helix et erreurs réseau/écriture. Qualification runtime et clôture non acquises. Voir la recette alpha.2 dans docs/QA.md.
- Retour arrière : conserver une sauvegarde du fichier favoris et des réglages avant essai ; restaurer l'archive alpha.1 et, si nécessaire, la sauvegarde des favoris (la projection schema 1 reste lisible par alpha.1, mais les exclusions ajoutées ne sont pas garanties préservées lors d'écritures anciennes). Les imports sont exclusivement locaux ; aucun désabonnement Twitch. Ne pas restaurer un ancien jeton expiré ou révoqué. Aucun changement système.

## Reprise alpha.1 — état courant (2026-12-13)

- `VERSION` : **0.6.8-alpha.1**, référence stable précédente 0.6.7. Clôture technique alpha.1 sur validations cumulées (hors interface dans le conteneur, Qt sur le poste utilisateur), avec smoke Quickshell SKIP accepté. Recette réelle Twitch/Wayland non effectuée. Aucun lot alpha.2 commencé. Les entrées historiques ci-dessous décrivent leurs états successifs.
- Dérogation utilisateur explicite : poursuivre sans Sway/swaymsg ni smoke Quickshell ; **smoke SKIP accepté**, jamais PASS. Les autres contrôles restent exigés. La validation préalable utilisateur (Qt 6.12.1, lint PASS, 63 PASS, 0 FAIL, 2 SKIP matériels audio, INI/composants PASS) concernait les sources antérieures, pas le nouveau QML. Gate préalable de cette reprise : hors interface PASS, lint/composants SKIP (outils absents), smoke SKIP accepté, code 77. Travaux réalisables poursuivis conformément à la demande ; aucune installation système.
- Acquis backend conservés sans changement : transactions verrouillées, migration schemaVersion 1 idempotente et non destructive, projection CLI channels/selected, résolution opportuniste des IDs via le worker existant.
- `TwitchFavoritesService` unique dans ShellRoot, transmis par WidgetHost à FavoritesPage ; `TwitchFavoritesState` porte la projection commune (liste, sélection persistée, profils, tri, état d'opération), deux workers existants mutualisés et un timer 60 s actif si au moins un widget Favoris est actif. Une seule transaction QML à la fois, publication après succès, aucune copie modifiable par widget, réponse profils obsolète écartée même si la liste revient à sa valeur précédente. Pas de nouveau collecteur ni d'appel Twitch supplémentaire.
- `TwitchFavoritesController` conserve l'intention de lecture, la reprise et la préférence INI par wid. `playbackChannel` distinct de la sélection persistée : ajout/sélection explicite réussi déclenche uniquement le lecteur demandeur (geste historique), suppression/chargement/sélection distante ne modifient pas le lecteur actif, y compris si le dernier favori disparaît. Stop reste disponible ; qualité, retries, première image, pan, réception et envoi chat suivent le canal de lecture. En l'absence de canal de lecture, le chat utilise la sélection existante. Studio reste passif. La synchronisation instantanée concerne les instances QML d'un même shell ; le client HTTP historique conserve sa transaction sur disque, sans mécanisme de notification interprocessus ajouté.
- Régressions JS : deux instances, partage du cache, sérialisation, suppression du dernier favori, sélection/add ciblés, persistance de la préférence de lecture, échec API, réponse périmée/ABA, destruction du demandeur, recréation, qualité et câblage chat/pan. Nouveau test `tests/qml/tst_TwitchFavoritesShared.qml` avec deux vrais contrôleurs QML et doubles de workers, inclus dans la suite composants déclarée PASS par l’utilisateur (pas de détail par test transmis).

### Validations exécutées sur les nouvelles sources

| Contrôle | Résultat réel |
|---|---|
| `scripts/test-module.sh twitch` | PASS (0), 89 tests Python ciblés et 24 suites JS, hors runtime |
| `scripts/test.sh` | PASS (0), 140 tests Python, 49 suites JS, Bash, AST/JSON/SVG ; relance PASS après mise à jour de VERSION |
| `scripts/test-release.sh` | SKIP (77), hors interface PASS, lint SKIP, composants/INI SKIP, smoke SKIP accepté |
| Qt 6 lint / Qt Quick Test / persistance INI | Conteneur : SKIP (outils absents). Poste utilisateur, archive partielle-reprise : lint PASS, composants PASS, INI PASS (écriture sur disque), résultats communiqués le 2026-12-13 ; nombre de tests et SKIP individuels non communiqués |
| Smoke Quickshell | SKIP accepté : quickshell, sway, swaymsg absents |
| Recette réelle Twitch/lecteur/Wayland | SKIP : environnement et compte de test indisponibles |

Itérations : premier ciblé FAIL (deux assertions de câblage chat/pan historiques), premier global FAIL (contrat façade shell à étendre d'un alias), tous corrigés et relancés avec succès. Une tentative de gate intermédiaire interrompue (TIMEOUT de la commande englobante) ; le gate final a terminé code 77, sans FAIL. Aucun accès au compte Twitch réel ni donnée utilisateur.

### Critères roadmap alpha.1 et reprise

- Migration sans perte/idempotence, persistance backend/relecture, fonctionnement local sans réseau : PASS tests Python ; acquis historiques conservés. Profils indisponibles : données locales préservées, état inconnu en simulation PASS.
- État partagé multi-instance, synchronisation et indépendance du canal de lecture : PASS tests JS/assemblage et suite composants Qt rapportée PASS. Absence de collecteur redondant : PASS statique et contrôle du service partagé avec workers factices. Lecture vidéo réelle non validée. Non-régression hors interface PASS.
- Clôture technique : les deux commandes Qt demandées ont été déclarées PASS par l’utilisateur sur les sources livrées. VERSION actualisé sans changement de code métier. Les critères automatisables de la roadmap sont couverts par les validations cumulées ; la recette complémentaire sur dashboard réel (docs/QA.md) reste non exécutée, sans affirmation de validation matérielle ou de flux réel. Le gate strict reste 77 (SKIP), jamais PASS global ; seule la dérogation smoke est accordée. Aucun développement alpha.2.
- Retour arrière : restaurer shell.qml, widgets/WidgetHost.qml, pages/FavoritesPage.qml, modules/twitch/{TwitchFavoritesController,TwitchToolbar,TwitchChat,ChatComposer}.qml, tests et documents modifiés depuis l'archive cumulative entrante ; supprimer les deux nouveaux types TwitchFavoritesState/Service et le test QML associé. Aucun retour arrière des données nécessaire pour ce lot QML ; les modifications persistées par le backend restent compatibles avec la reprise entrante.

## Historique des reprises précédentes (conservé pour traçabilité)


- Référence : v0.6.7 (VERSION inchangé).
- v0.6.8-alpha.1 : préparation partielle, non livrable comme version terminée.
- Transactions favoris natives et historiques sérialisées par verrou local ; test de concurrence ajouté.
- Gate initial : hors interface PASS, Qt/Quickshell SKIP (77), outils absents. Refactoring QML bloqué par AGENTS.md.
- Tests ciblés Twitch PASS ; suite finale interrompue par limite de temps.
- Restent : migration, état QML partagé, séparation lecture/favoris, résolution des identités et recette runtime. Aucun lot suivant commencé.
- Retour arrière : restaurer backend/favorites.py, backend/native_favorites.py et tests/test_favorites.py depuis v0.6.7 ; format de données inchangé.

## Reprise alpha.1 — migration locale
- Migration automatique sous verrou vers schemaVersion 1, groupe Non classés, identifiants non résolus conservés, projection historique channels/selected inchangée. Aucun appel réseau ajouté.
- Tests ciblés Twitch et suite hors interface PASS ; nouvelle exécution du gate interrompue par limite de temps. Qt/Quickshell toujours non validés.
- Restent la résolution des IDs, la synchronisation QML et l'indépendance du lecteur. VERSION inchangé ; alpha.1 non clôturée.
- Retour arrière du format : avant restauration du backend historique, convertir favorites[].login en channels et conserver selected ; sauvegarder le fichier original.

## Reprise alpha.1 — identités Twitch
- Résolution opportuniste via le worker Helix existant ; écriture transactionnelle des IDs non résolus, sans écrasement ni réinsertion. Les collisions restent non résolues.
- Tests ciblés Twitch PASS ; suite complète interrompue par timeout. Qt non validé, aucun changement QML.
- Restent état QML partagé, indépendance du lecteur et recette runtime. VERSION inchangé. Retour arrière : restaurer favorite_profiles.py et favorites.py de la reprise précédente ; les IDs persistés restent compatibles.

## Reprise de clôture — 2026-12-13
- Gate préalable exécuté intégralement : hors interface PASS (140 tests Python, JavaScript, Bash, AST/JSON/SVG), lint et composants Qt SKIP (outils Qt 6 absents), smoke SKIP (quickshell, sway, swaymsg absents), code 77. AGENTS.md interdit donc le refactoring QML dans cet environnement.
- Tests ciblés Twitch PASS (0). Suite autonome relancée ensuite : timeout pendant les tests JavaScript ; la suite intégrée au gate avait terminé avec succès sur les mêmes sources.
- Validation utilisateur antérieure : Qt 6.12.1, lint PASS, 63 PASS / 0 FAIL / 2 SKIP audio, smoke SKIP, gate 77. Ce résultat ne constitue pas un gate compatible réussi.
- Recette alpha.1 : migration, persistance du modèle et identités déjà validées par l'utilisateur ; état partagé, synchronisation multi-instance, indépendance du lecteur et leurs régressions restent à implémenter après gate compatible. Fonctionnement hors ligne et absence de collecteur supplémentaire à confirmer sur le résultat final ; non-régression hors interface PASS sur la base actuelle uniquement.
- Aucun changement métier ni alpha.2 ; VERSION reste 0.6.7. Livraison cumulative partielle. Reprise : exécuter scripts/test-release.sh sur environnement compatible, obtenir 0, puis implémenter et tester le lot QML. Retour arrière de cette reprise : restaurer uniquement les documents modifiés.

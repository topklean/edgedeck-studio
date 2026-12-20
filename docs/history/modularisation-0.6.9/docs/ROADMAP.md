# Roadmap validée — Favoris Twitch

## v0.6.8-alpha.1
État partagé, source unique de vérité, séparation favoris/lecture, migration non destructive, persistance et non-régression. Préserver les interfaces existantes.

## v0.6.8-alpha.2
OAuth user:read:follows en conservant les scopes existants ; import manuel complet des chaînes suivies avec pagination, fusion additive atomique, exclusions persistantes et erreurs.

## v0.6.8
Widget dédié intégré au Studio et au lecteur existant ; affichage des chaînes et réutilisation des services Twitch.

## v0.6.9
Groupes personnalisés, tri, recherche, ordre manuel, glisser-déposer, sélection multiple, liste/grille, profil hors ligne minimal et préférences par widget. Complément utilisateur : réglages de présentation et police par widget dans Studio, gestion globale explicite depuis Studio et panneau d’organisation agrandi.

## v0.7.0
Tests complets, recette fonctionnelle, stabilisation, corrections et documentation finale.

## Contrat transversal validé
- Import : compte existant, toutes les pages, identité Twitch unique, aucun doublon, préserver groupes et ordre. Ne jamais retirer automatiquement une chaîne non suivie ni désabonner sur Twitch. Échec : aucune modification locale.
- Favoris : ajout manuel par login, suppression locale confirmée (une confirmation par opération multiple), exclusion par ID persistante, ajout manuel levant l’exclusion. Ne jamais interrompre la lecture lors d’une suppression.
- Groupes : un niveau, un groupe par favori, création/renommage/réorganisation/suppression, groupes vides autorisés. Non classés est non supprimable et reçoit les nouveaux favoris non affectés. Suppression de groupe : transfert vers Non classés dans l’ordre relatif, sans suppression ni exclusion. Déplacement individuel ou multiple.
- Widget : sections repliables, liste/grille, avatar, nom, statut, catégorie, audience, densité adaptative, édition intégrée, recherche chaîne/groupe, tri manuel/alphabétique/audience/direct. Direct prioritaire en consultation ; ordre manuel strict en édition. Glisser-déposer uniquement en tri manuel sans recherche. Sélection multiple pour déplacement/suppression. Préférences, filtres et replis persistants par widget. Style existant, sans miniatures vidéo ni effets superflus.
- Lecture : clic direct remplace éventuellement le stream dans le lecteur existant ; hors ligne ouvre un profil minimal. Aucune lecture automatique à l’import ou à l’ouverture du Studio. Gestion indépendante du cycle de vie du lecteur.
- Architecture : favoris, groupes, ordre et exclusions globaux ; affichage, tri, filtres et replis par widget. Services/collecteurs existants, aucun collecteur redondant. Studio passif sur cache réel. Pas de base de données, framework, cloud, multicomptes, notifications ni export/import local supplémentaire.
- Persistance : réutiliser la configuration existante si possible. Modèle indicatif schemaVersion, groups [{id,name}], favorites [{id,login,groupId}], excludedIds ; ordre des tableaux = ordre manuel. Adapter au code réel. Migration automatique, idempotente, non destructive ; anciens favoris dans Non classés, résoudre les IDs si possible, conserver les logins non résolus ; aucune dépendance à la disponibilité immédiate de Twitch.
- Robustesse : conserver les données locales en cas d’erreur réseau/API, distinguer inconnu/périmé de hors ligne, aucune importation partielle, aucune relance infinie, préserver les fonctions existantes.

## Recette par lot
Alpha.1 : migration sans perte/idempotence, état partagé multi-instance, persistance après redémarrage, fonctionnement hors ligne, continuité du lecteur, absence de collecteur supplémentaire et non-régression.
Alpha.2 : pagination, déduplication, préservation groupes/ordre, exclusions et réintégration manuelle, atomicité sur erreur.
0.6.8 : intégration widget/Studio/lecteur, cache passif, absence de lecture automatique.
0.6.9 : indépendance des préférences, suppression de groupe sans perte, déplacements et interactions.
0.7.0 : recette complète ; distinguer PASS, FAIL et SKIP, ne pas assimiler statique et runtime Qt/Quickshell.

Ne pas anticiper les lots suivants. Les décisions antérieures restent consultables dans [la roadmap historique](../../../ROADMAP_HISTORY_v0.6.7.md), sauf calendrier remplacé par celui-ci.


# Chantier transversal — modularisation EdgeDeck

Cadrage du 16 décembre 2026 : [architecture cible](../../../ARCHITECTURE_TARGET.md). Numérotation indépendante des versions Twitch ci-dessus. Aucun remplacement de la qualification 0.6.9/0.7.0 ; aucun numéro de version attribué à ces lots. Chaque lot nécessite un périmètre autorisé, des preuves et un retour arrière ; les lots indépendants peuvent être parallélisés après stabilisation des contrats. Aucun refactoring QML avant gate compatible ou dérogation explicite limitée.

## Lot 0 — Formalisation documentaire
Architecture, plan, règles de reprise et suivi ; aucun code. Voir DEV_STATE pour la validation réelle.
Statut : clos (documentation uniquement ; voir les preuves dans DEV_STATE).

## Lot 1 — Sécuriser l'existant
Qualifier 0.6.9 et traiter la stabilisation Twitch 0.7.0 selon la roadmap existante ; établir baseline et dépendances. Sortie : preuves et gate préalable compatible avant refactoring.
Statut : clos — référence 0.6.9 acceptée, baseline et dépendances documentées, corrections ciblées de stabilisation effectuées ; recette R01–R10 validée globalement, gate 77 sans FAIL accepté par dérogation limitée à cette clôture (DEV_STATE). La livraison 0.7.0 et sa qualification complète restent distinctes ; aucun gate préalable 0 pour un futur refactoring, aucune dérogation reconduite.

## Lot 2 — Définir l'architecture modulaire
Préciser frontières et contrats minimaux ; aucune nouvelle technologie. Sortie : contrats et critères vérifiables.
Statut : clos sur le seul périmètre documentaire — [architecture cible](../../../ARCHITECTURE_TARGET.md), cartographie de l'existant, décisions et risques, [contrats M01–M06 et critères](../../../contracts/modular-boundaries.md). VERSION 0.6.9 inchangée ; preuves dans [DEV_STATE](../DEV_STATE.md). Aucun registre implémenté, aucune nouvelle qualification runtime ni dérogation QA. Avant tout refactoring QML, gate compatible 0 ou dérogation explicite applicable.

## Lot 3 — Créer le système d'extensions
Manifeste, registre déterministe, validation IDs, chemins et dépendances. Sortie : tests de découverte et rejet.
Statut : [registre hors ligne API 1](../../../../plugins/README.md) clos sur preuves croisées. Gate 77 accepté par dérogation limitée à la clôture du lot 3 et désormais expirée, voir [DEV_STATE](../DEV_STATE.md). Aucun raccordement QML.

## Lot 4 — Découpler les widgets du Core
Hôte générique et contexte minimal ; adapter sans casser l'historique. Sortie : ajout sans modification de shell.qml.
Statut : clos sous dérogation limitée, hôte M02 par injection en mémoire. Gate 77 et recette Deck non confirmée, voir le suivi décrit dans [DEV_STATE](../DEV_STATE.md).

## Lot 5 — Découpler Studio GUI
Onglets par ID, hôte générique, chargement à la demande des nouvelles contributions ; préserver focus, zoom et cycle historique. Sortie : ajout sans modifier StudioWindow.qml.
Statut : clos sous dérogation limitée du mainteneur, gate 77 et recette M03 non confirmée. Voir [recette M03](QA.md) et [état du lot](../DEV_STATE.md).

## Lot 6 — Généraliser les paramètres
Persistance additive par instance, validation locale, conservation des données inconnues. Sortie : round-trip et non-régression schéma 1.
Statut : clos sous dérogation limitée. FileView PASS sur poste, gate 77 et recette M04 non confirmée. Voir [état](../DEV_STATE.md).

## Lot 7 — Stabiliser les services partagés
Interfaces étroites, cycle de vie, unicité collecteurs et lecteurs. Sortie : tests multi-consommateurs et aperçu passif.
Statut : clos sous dérogation limitée. Gate 77 et [recette M05](QA.md) non confirmée. Voir [état](../DEV_STATE.md).

## Lot 8 — Préparer le multi-device
Contrat minimal Deck/cible/capacités, écrans natifs ; aucun adaptateur futur. Sortie : contrat testé sans changement matériel.
Statut : clos sous dérogation limitée pour le [contrat en mémoire](../../../contracts/deck-target.md). Gate 77 et recette sur poste non confirmée. Voir [état](../DEV_STATE.md).

## Lot 9 — Créer un Lab générique
Lancement isolé widget/onglet, doubles de services, design existant. Sortie : tests sans compte ni matériel réel.
Statut : [Lab](../../../../lab/README.md) clos sous dérogation limitée. Trois montages Quickshell et composants Qt validés sur le poste après correction du test. Gate 77. Voir [état](../DEV_STATE.md).

## Lot 10 — Automatiser les extensions
Modèle et commandes create-plugin, dev-plugin, test-plugin, test-contracts ; intégration aux tests existants. Sortie : création et validation reproductibles.
Statut : [commandes](../../../../plugins/README.md) closes sous dérogation limitée. Trois montages PASS après correction des URL, gate 77. Voir [état](../DEV_STATE.md) et [recette](QA.md).

## Lot 11 — Adapter documentation et règles
Contextes locaux, dépendances publiques, reprise ciblée conditionnée aux pilotes qualifiés. Sortie : procédure de reprise et périmètres explicites.
Statut : clos (périmètre documentaire uniquement) — [guide](../../../EXTENSION_DEVELOPMENT.md), [modèle](../../../templates/PLUGIN_CONTEXT.md), règles et index synchronisés. Aucun changement applicatif. Reprise ciblée inactive jusqu’à qualification et activation explicite au lot 15.

## Lot 12 — Pilote Audio Waveform
Partir de la branche existante après qualification et intégration coordonnée ; regrouper code, paramètres, animations, tests. Sortie : autonomie et non-régression.
Statut : clos sous dérogation limitée du mainteneur (PR #13, gate 77, validation globale sans détail de recette). Regroupement [Waveform](../../../../modules/audio/waveform/MODULE_CONTEXT.md), intégration native bornée et paramètres M04 ; voir [DEV_STATE](../DEV_STATE.md). Qualification croisée et activation de la reprise ciblée réservées au lot 15.

## Lot 13 — Pilote Devices
Onglet indépendant, écrans disponibles et association Deck ; aucun inventaire généraliste. Sortie : intégration sans édition manuelle de l'hôte.
Statut : clos sous dérogation limitée du mainteneur (PR #14, gate 77, recette Devices acceptée globalement). [Pilote](../../../../plugins/devices/MODULE_CONTEXT.md) : association en mémoire, préconditions d’écran, aucun multi-Deck actif ; aucune modification de l’hôte. Voir [DEV_STATE](../DEV_STATE.md). Coexistence au lot 14, qualification et activation de la reprise ciblée réservées au lot 15.

## Lot 14 — Valider le parallèle
Branches/worktrees séparés, Waveform et Devices, aucun conflit central pour changements locaux. Sortie : intégration et coexistence testées.
Statut : clos sous dérogation limitée du mainteneur (PR #15, gate 77, recette acceptée globalement). Régressions sur branches distinctes, fusion sans conflit dans les deux ordres (arbres identiques), coexistence simulée ; [recette](QA.md#lot-14--validation-du-parallèle) native à qualifier au lot 15. Aucun changement applicatif ni activation de la reprise ciblée.

## Lot 15 — Qualifier et stabiliser
Tests unitaires, contrats, intégration, configurations, ressources et recette Qt/Quickshell. Sortie : qualification réelle, activation explicite de la reprise ciblée.
Statut : clos (PR #16) — [matrice et contrôles](QA.md#lot-15--qualification-croisée-et-stabilisation), gate 0, FileView, Lab et recette réelle déclarés confirmés globalement par le mainteneur ; conteneur 77, sans dérogation. Reprise ciblée explicitement activée pour un périmètre local démontré. Les limites natives M01/M02 demeurent : aucune extension audio générique ou nouveau contrat.

## Lot 16 — Migrer progressivement l'historique
Uniquement bénéfice concret, coexistence et rollback. Sortie : non-régression par migration.
Statut : clos (PR #17, accord global du mainteneur sur le candidat présenté avec gate 77, sans détail de recette ni nouveau PASS natif déduit). Migration ciblée des quatre normalisations historiques de préférences Twitch vers le propriétaire métier, façades et schéma 1 conservés ; [recette](QA.md#lot-16--migration-ciblée-des-préférences-twitch). Aucun refactoring QML, aucune migration de données, pas de conversion générale.

## Lot 17 — Reporter les évolutions non indispensables
Stream Deck, Android Wi-Fi/USB, IPC, renderers alternatifs et plugins tiers : études/lots distincts sur autorisation, pas d'implémentation dans ce chantier.
Statut : reporté.

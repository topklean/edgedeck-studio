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

Ne pas anticiper les lots suivants. Les décisions antérieures restent consultables dans [la roadmap historique](ROADMAP_HISTORY_v0.6.7.md), sauf calendrier remplacé par celui-ci.

# Chantier transversal — modularisation EdgeDeck

Lots 0–16 clôturés, indépendants de la version Twitch. VERSION 0.6.9 ; aucune livraison 0.7.0. Les statuts détaillés, critères et décisions de clôture sont dans la [roadmap intégrale](history/modularisation-0.6.9/docs/ROADMAP.md). Voir [état et preuves](../DEV_STATE.md), [architecture](ARCHITECTURE_TARGET.md) et [contrats M01–M06](contracts/modular-boundaries.md).

| Lot | Périmètre | Statut / réserve |
|---|---|---|
| 0 | Formalisation documentaire | Clos, documentaire |
| 1 | Sécuriser l'existant | Clos, 0.6.9 acceptée, gate 77 sous dérogation limitée |
| 2 | Architecture et contrats | Clos, documentaire |
| 3 | Registre API 1 | Clos, gate 77 sous dérogation limitée |
| 4 | Hôte Deck M02 | Clos, injection mémoire, gate 77 sous dérogation limitée |
| 5 | Hôte Studio M03 | Clos, chargement différé, gate 77 sous dérogation limitée |
| 6 | Persistance M04 | Clos, FileView PASS rapporté, gate 77 sous dérogation limitée |
| 7 | Services M05 | Clos, gate 77 sous dérogation limitée |
| 8 | Deck/cible native | Clos, gate 77 sous dérogation limitée, aucun multi-Deck actif |
| 9 | Lab générique | Clos, trois montages et composants validés sur poste, gate 77 sous dérogation limitée |
| 10 | Commandes extensions | Clos, trois montages PASS après correction, gate 77 sous dérogation limitée |
| 11 | Règles et contextes | Clos, documentaire |
| 12 | Waveform | Clos, validation globale et gate 77 sous dérogation limitée |
| 13 | Devices | Clos, recette acceptée globalement et gate 77 sous dérogation limitée |
| 14 | Parallèle / coexistence | Clos, recette acceptée globalement et gate 77 sous dérogation limitée |
| 15 | Qualification croisée | Clos, gate 0/FileView/Lab/recette confirmés globalement par le mainteneur ; conteneur 77, reprise ciblée active sous conditions |
| 16 | Migration ciblée Twitch | Clos, accord global de fusion sur candidat gate 77, aucun PASS natif individuel déduit |

Aucune dérogation antérieure active. Avant tout refactoring QML : gate préalable compatible 0 ou dérogation explicite strictement applicable ; [recette](QA.md), qualification réelle séparée et rollback requis. Les limites des contrats et la qualification 0.7.0 restent inchangées.

## Lot 17 — Reporter les évolutions non indispensables

Statut : reporté. Stream Deck, Android Wi-Fi/USB, IPC supplémentaire, renderers alternatifs et plugins tiers restent des études/lots distincts soumis à autorisation. Aucun de ces développements n'est engagé.

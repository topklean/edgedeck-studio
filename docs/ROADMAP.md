# Roadmap validée — Favoris Twitch

## v0.6.8-alpha.1
État partagé, source unique de vérité, séparation favoris/lecture, migration non destructive, persistance et non-régression. Préserver les interfaces existantes.

## v0.6.8-alpha.2
OAuth user:read:follows en conservant les scopes existants ; import manuel complet des chaînes suivies avec pagination, fusion additive atomique, exclusions persistantes et erreurs.

## v0.6.8
Widget dédié intégré au Studio et au lecteur existant ; affichage des chaînes et réutilisation des services Twitch.

## v0.6.9
Groupes personnalisés, tri, recherche, ordre manuel, glisser-déposer, sélection multiple, liste/grille, profil hors ligne minimal et préférences par widget. Complément utilisateur : réglages de présentation et police par widget dans Studio, gestion globale explicite depuis Studio et panneau d’organisation agrandi.

## Complément utilisateur — Audio Waveform (candidat séparé)
Dix visualisations stationnaires de l’enveloppe de crêtes audio réelle (dont deux inspirées des captures utilisateur : Wire Mesh et Neon Dual), choix de forme/source, sensibilité, réactivité, maintien des crêtes, halo, symétrie et densité par widget dans Studio, détection des flux de lecture via le catalogue audio partagé, aperçu passif et arbitrage des moniteurs. Qualification Qt/PipeWire requise avant fusion ; ne change ni l’ordre de qualification Twitch ni VERSION. Pas de PCM/FFT dans ce périmètre initial.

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

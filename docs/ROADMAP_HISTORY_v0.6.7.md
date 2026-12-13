# Roadmap de consolidation — proposée et engagée à partir de v0.5.11

## v0.6.7 · Robustesse des collecteurs

Rejet des lignes JSON non objet et des valeurs CPU non numériques ou non finies avant publication ; dernière donnée valide conservée. Les messages d’erreur métier restent acceptés. Tests de régression QML simulé et protocole Python. Optimisations CPU, mémoire et cycle de vie reportées ; prochaine cible v0.7.0 après recette.

## v0.6.6.1 · Contexte IA compact

Documentation ciblée, contrats détaillés conservés sous docs/history/v0.6.6. Aucun changement métier. Suite initialement prévue, révisée en v0.6.7.

## v0.6.6 · Consolidation backend

Les collecteurs système historique et Monitoring partagent un module de lecture locale sans effet à l’import, avec leurs politiques de décodage historiques. Monitoring utilise désormais backend_protocol.emit. Les CLI, champs JSON, cadences, processus QML et politiques Twitch restent inchangés. Aucun changement de configuration.


## v0.6.5 · États visuels de Studio

La v0.6.4 est validée. La v0.6.5 harmonise les composants graphiques de Studio et leurs états sur neuf palettes. La consolidation des services et collecteurs en v0.6.6 reste à confirmer après recette.

## v0.6.4 · Fenêtre Studio

La v0.6.3.6 clôt le lot Twitch validé. La v0.6.4 sépare l’en-tête et le zoom dans Studio. L’harmonisation graphique envisagée pour la v0.6.5 reste à confirmer après recette.

## v0.6.3.6 · Contrôleur du chat Twitch

La v0.6.3.5 est validée. La v0.6.3.6 termine la séparation des contrôleurs Twitch. La refactorisation de Studio est prévue après validation de ce lot.

## v0.6.3.5 · Contrôleur de lecture Twitch

La recette des favoris v0.6.3.4 est validée. La v0.6.3.5 isole la lecture Twitch et les statistiques. Après validation, le prochain lot prévu concerne le chat.

## v0.6.3.4 · Contrôleur des favoris Twitch

La v0.6.3.3 validée sert de référence. La v0.6.3.4 isole les favoris. Étapes proposées après recette du lot courant — lecture, reconnexion et statistiques en v0.6.3.5, chat en v0.6.3.6 puis Studio en v0.6.4.

Les numéros suivants sont indicatifs ; chaque lot exige sa propre demande et validation. v0.5.11 est livré pour la documentation. v0.5.12 livre l’outillage QA ; v0.5.12.1 consolide les défauts remontés sur Arch. Node.js et Sway restent facultatifs sur le poste. Le retour utilisateur v0.5.12.1 donne PASS pour Python, lint et Qt Quick Test, SKIP pour JS et smoke (77). La v0.5.13 livre l’extraction audio ; le démarrage Arch est rapporté réussi, la recette audio reste à confirmer. La v0.5.13.1 corrige les deux avertissements Studio avant le prototype Qt ; compatibilité système Qt/Quickshell distincte. v0.5.14 livre le prototype IPC Qt par rôle ; routage effectif, hotplug et continuité restent à mesurer sur Arch.

| Version envisagée | Lot | Critère de sortie |
|---|---|---|
| 0.5.11 | Documentation et contrats | Code et tests inchangés ; archives historiques préservées |
| 0.5.12 | Validation QML et démarrage | Outillage livré ; tests hors interface verts ; gate réel en attente (77 dans l’environnement de livraison) |
| 0.5.12.1 | Correctifs QA | Node facultatif, outils Qt 6, ressources HTTP et dialogue sans boucle dans le bilan Arch ; smoke SKIP |
| 0.5.13 | Extraction du service audio | Livré : une seule source partagée et façades compatibles ; catalogue/ordre/volume/peak à confirmer sur le poste |
| 0.5.13.1 | Correctifs Studio | URL INI locale et booléens ; persistance et recette audio à confirmer sur Arch |
| 0.5.14 | Prototype de sélection Qt (livré, à qualifier) | Deux lecteurs sur deux sorties, hotplug et continuité mesurés sur Arch |
| 0.5.14.1 | Correctif IDs Qt (livré, à qualifier) | IDs IPC non vides et route native vers medias démontrée dans QPWGraph, deux lecteurs indépendants |
| 0.5.15 | Routage individuel vers sorties existantes (livré, retour Arch partiel) | Wid et FL/FR vers medias observés pour Twitch ; deux lecteurs et nommage natif à qualifier |
| 0.5.16 | Affectations Studio et documentation illustrée | Sélecteur, persistance, galerie ; recette utilisateur 11/11 cochée, sans nouveau journal complet |
| 0.5.17 | Commandes logiques des lecteurs / fidélité des illustrations (livré, à qualifier) | Handles Qt uniques par wid, volume/mute individuels, pistes natives et garde AUX inchangées ; nommage natif non résolu |
| 0.5.17.1 | Correctif de démarrage et fond noir documentaire | Import QtQml, contrôle statique et recette runtime ; aucune fonctionnalité nouvelle |
| 0.5.17.2 | Harmonisation UX avant consolidation | Suppression popup Lecteurs, configuration Studio, champ chat et clavier overlay ; recette tactile requise |
| 0.5.17.3 | Correctif clavier | Qt 6.12.1 : 27 PASS, 2 SKIP, aucun FAIL ; recette tactile partielle |
| 0.5.17.4 | Finitions UX et effacement Unicode | Popup audio zoomé, clavier compact/translucide, pagination masquée et emojis ; recette réelle avant consolidation |
| 0.5.17.5 | Sélection des pistes du tiroir et QA popup | Lisibilité et zoom, mêmes clés et store ; Qt réel requis |
| 0.5.17.6 | Faders sans contours noirs, style B et mesure stéréo | Recette utilisateur 15/15 déclarée ; aucun nouveau journal Qt complet |
| 0.6.0 (livré, à qualifier) | Frontières backend Twitch : transport, OAuth, émission JSON | CLI et contrats préservés ; tests hors réseau et recette sur poste |
| Lots ultérieurs, à autoriser | Services du shell, validation/catalogue, contrôleurs Twitch, Studio | Un domaine à la fois, façades compatibles, tests réels avant déplacement |

Demande utilisateur : pas de création, suppression ou administration de bus, réutiliser les sorties existantes. La séparation mixage/écoute reste entièrement externe ; Qt ne fournit pas de nommage natif public via AudioOutput.

Priorité : [audio](AUDIO_ROUTING.md) comme domaine autonome. Les futurs OBS/YouTube et lecteur musical ne sont pas implémentés par anticipation. Ne pas changer le schéma sans justification et accord. Ne pas réécrire en Web/Go/Rust, créer de microservices ni introduire de registre de plugins dynamique. Une organisation par domaine est la cible, pas une obligation de déplacer tous les fichiers.

Risques principaux : couplage des vues Twitch à `page`, large surface de `service: root`, validation et persistance dispersées, frontières Python désormais extraites en v0.6.0, lacune de test runtime. Les améliorations de performances exigent des mesures préalables.

# Changelog — EdgeDeck Studio

## Lot 16 — Migration historique ciblée, clôture (2026-12-18)

- Les normalisations des préférences Twitch appartiennent au module métier, conservant les façades Core et les données schéma 1. Pas de refactoring QML, changement fonctionnel ou migration de données. Validation globale et accord du mainteneur sur le candidat avec gate 77 ; aucun PASS natif individuel déduit. VERSION 0.6.9.

## Lot 15 — Qualification croisée, clôture (2026-12-18)

- Matrice de sortie des contrats et pilotes ; contrôles hors interface et création/rejet des modèles PASS, gate strict 77, Lab et FileView SKIP. Gate 0, FileView, Lab et recette réelle confirmés globalement par le mainteneur ; reprise ciblée activée sur périmètre démontré, aucune dérogation ni changement applicatif. VERSION 0.6.9.

## Lot 14 — Validation du parallèle, clôture sous dérogation limitée (2026-12-18)

- Régressions locales Waveform et Devices sur deux branches/worktrees isolés ; intégration dans les deux ordres, sans conflit et avec arbres identiques. Test commun de coexistence avec doubles JS/Qt ; aucun changement applicatif, aucun nouveau contrat ni activation de la reprise ciblée. Recette acceptée globalement, gate 77 et SKIP résiduels acceptés pour la PR #15 uniquement. VERSION 0.6.9.

## Lot 13 — Pilote Devices, clôture sous dérogation limitée (2026-12-18)

- Contribution Studio autonome M01/M03 : sorties natives, capacités M06, association du Deck principal en mémoire et diagnostic des préconditions d’écran multi-Deck. Aucun changement de sélection réelle, de schéma/persistance ou de l’hôte. Recette Devices acceptée globalement ; lint, composants et INI PASS rapportés sur le poste, gate 77, SKIP résiduels acceptés pour la PR #14 uniquement. VERSION 0.6.9 conservée.

## Lot 12 — Pilote Audio Waveform, clôture sous dérogation limitée (2026-12-18)

- Reprise des dix formes de la PR #1, regroupement local, paramètres M04 par instance et broker de crêtes partagé. Aperçu passif et source explicite conservée. Validation globale utilisateur et SKIP résiduels acceptés pour la PR #13 (gate 77) ; aucun PASS runtime individuel annoncé. VERSION 0.6.9.

## Lot 11 — Documentation et règles, clôture documentaire (2026-12-18)

- [Guide de reprise des extensions](../../EXTENSION_DEVELOPMENT.md), périmètres local et partagé, dépendances publiques et [modèle de contexte local](../../templates/PLUGIN_CONTEXT.md).
- Reprise ciblée inactive jusqu’à qualification des pilotes et activation explicite au lot 15. Aucun changement applicatif, ni nouvelle qualification runtime ou version.

## Lot 10 — Automatisation des extensions, clôture sous dérogation limitée (2026-12-18)

- [Commandes](../../../plugins/README.md) de création, de développement et de validation, avec modèles de widget et d’onglet. Intégration aux suites core et globale.
- Correction du chemin des vues de contribution quand Qt omet le séparateur final du répertoire projet.

## Lot 9 — Lab générique, clôture sous dérogation limitée (2026-12-18)

- [Lab](../../../lab/README.md) hors écran ou en fenêtre explicite pour une contribution M01, avec hôtes M02/M03, thèmes existants et données locales simulées. Montage réel non qualifié. Aucun changement de production.

## Lot 8 — préparation multi-device, clôture sous dérogation limitée (2026-12-18)

- [Contrat Deck et écran natif](../../contracts/deck-target.md), tests de correspondance avec le shell et test Qt sur écran simulé. Aucun changement de sélection, de persistance ou de matériel.

## Lot 7 — services partagés, clôture sous dérogation limitée (2026-12-18)

- Les vues consultent les capacités du service et libèrent les références lors de son remplacement. Le shell demande la lecture à la page existante.
- Favoris partagés, refus des sélections absentes ou incohérentes, navigation après acceptation, conservation du cache sur réponse invalide et détachement des listes inactives. Contrôle du format des caches fournis aux contributions Deck et aperçu. Régressions multi-consommateurs et [recette M05](docs/QA.md).

## Lot 6 — paramètres M04, clôture sous dérogation limitée (2026-12-17)

- Ajout des fonctions JavaScript de conservation et de validation par instance et de la recette sur copie. DashboardStore restitue les données inconnues par identité et vérifie la cible après validation. Le lanceur FileView isolé utilise la racine du dépôt pour résoudre les imports Quickshell. Contrôle FileView réussi sur poste. Gate 77 et recette M04 non confirmée acceptés pour cette clôture.

## Lot 5 — Studio M03 sous dérogation limitée (2026-12-17)

- Sélection par ID. Les quatre panneaux natifs restent montés. Studio lit M01 à la première ouverture et charge chaque nouvelle page à sa première visite. Aucun changement de VERSION ou de données.

## Lot 4 — clôture sous dérogation limitée (2026-12-17)

- Résolution JavaScript des vues déclarées et projection isolée du contexte par instance, avec tests hors interface. Montage QML par registre injecté pour les contributions non natives hors tiroir. Gate 77 et recette Deck non confirmée, aucun nouveau type persistant.

## Lot 3 — registre hors ligne accepté par dérogation QA limitée (2026-12-16)

- Découverte des manifestes API 1, contrôle des vues, identités et dépendances, diagnostics déterministes et tests Core. Aucun chargement QML ni changement de schéma ou de VERSION.

## Documentation — lot 2, architecture modulaire (2026-12-16)

- Cartographie de la base 0.6.9, frontières Core/Deck/Studio/extensions/services, décisions, couplages et risques ; contrats M01–M06 avec critères vérifiables et distinction entre existant et cible.
- Livraison uniquement documentaire : VERSION 0.6.9, schéma, runtime, services, tests et ressources inchangés. Aucun registre, extraction QML, fusion Waveform ou nouvelle dérogation QA.

## v0.6.9 — clôture du lot 1 (2026-12-16)

- Organisation des favoris Twitch et réglages par instance, gestion globale explicite depuis Studio : recette R01–R10 acceptée globalement par le mainteneur.
- Stabilisation : choix de préférence sur l'index du signal, protection de la destruction des clients du service, régressions Qt et JS ; harnais Qt distinguant une cible qtchooser absente d'un vrai échec.
- Suite hors interface PASS ; lint, composants (75 PASS, 0 FAIL, 2 SKIP) et INI PASS rapportés sur le poste avant passage de VERSION. Gate 77 (smoke non exécuté) accepté par dérogation limitée au lot 1 ; pas de gate 0 ni de nouvelle qualification matérielle.
- VERSION 0.6.9 ; aucune migration, intégration Waveform ni modification du périmètre des lots suivants. La livraison 0.7.0 reste distincte.

## Documentation — captures réelles Deck et Studio

- Neuf captures WebP fournies par le mainteneur : monitoring, Overview, Twitch, tiroir audio, favoris et quatre onglets de Studio. Vitrine EN/FR et galerie mises à jour ; aucune retouche et aucun changement applicatif.

## Documentation — vitrine GitHub et guide utilisateur

- README public en anglais et version française synchronisée, présentation du produit, état de qualification et démarrage Git. Ancien README archivé intégralement avec liens relatifs adaptés ; guide utilisateur et galerie de captures créés.
- Illustration existante explicitement conceptuelle ; aucune capture runtime réelle disponible pour publication à ce stade. Installation et règles de maintenance documentaire actualisées. Aucun changement applicatif ni de VERSION.

## Documentation — transition Git (0.6.9 en qualification)

- Dépôt exclusif `topklean/edgedeck-studio` comme source de vérité ; reprise depuis Git, publication vérifiée, protection des modifications locales et historique, ZIP facultatif de release. AGENTS, RELEASE, DEVELOPMENT et index harmonisés.
- Intégration de la refonte documentaire, sans changement applicatif ni de VERSION ou qualification.

## Documentation — refonte des règles de développement (0.6.9 en qualification)

- `AGENTS.md` réorganisé en règles permanentes, lectures ciblées, autonomie encadrée, invariants, commandes, QA et Definition of Done. Chemins réels des contrats et commandes vérifiés.
- Ajout de `docs/RELEASE.md` et `docs/DOCS_GUIDE.md` ; harmonisation de DEVELOPMENT, Design System et QA, navigation documentaire actualisée. La dérogation smoke alpha.1 est conservée comme décision historique dans DEV_STATE, pas comme autorisation courante.
- Documentation uniquement : aucun changement applicatif, de schéma, de VERSION ni de qualification 0.6.9.

## v0.6.9 · Complément Studio et agrandissement (en qualification)

- Inspecteur de la liste Twitch : police 12–32 px (défaut 14), mode, classement, statut, recherche, dépliage ; persistance individuelle via `favoritePrefs`. Lignes et grille adaptatives.
- Gestion globale explicite depuis Pages et widgets et l’inspecteur : même service transactionnel, aucun lecteur ou collecteur supplémentaire, aperçu du canvas toujours passif. Panneau de filtres/édition jusqu’à 720/960 px, édition sur la hauteur disponible, contrôles 56 px, texte 18 px.
- Référentiel fonctionnel et recette actualisés ; qualification Qt/Quickshell restante, VERSION inchangé.

## Documentation — référentiel fonctionnel (0.6.9 en qualification)

- Ajout de `docs/FUNCTIONALITIES.md` : spécifications par domaine, identifiants documentaires, statut, paramètres, limitations, matrice de recette et inventaire du catalogue courant (118 types, 94 métriques). Règle de maintenance dans `AGENTS.md` et liens dans README/PROJECT_CONTEXT. Aucun changement de code, schéma, VERSION ou statut QA.

## v0.6.9 · Organisation des favoris (en qualification)

**Correctif visuel :** menu ⋯ et édition des favoris aux couleurs du thème actif, contrôles agrandis (48 px, texte 16 px), panneau centré jusqu’à 560 px de large et fermeture toujours accessible hors du défilement. Menus déroulants, boutons et dialogues associés harmonisés. Tests hors interface PASS ; Qt/Quickshell SKIP, rendu réel à confirmer.

Groupes personnalisés, déplacement et retrait multiples transactionnels, ordre manuel, recherche, filtres, tri, liste/grille, replis et préférences par widget. Édition depuis la liste dédiée, import et ajout local, profil minimal hors ligne/inconnu, drag & drop en tri manuel sans recherche. Aucun nouveau lecteur, collecteur, scope ni changement de schéma. Qualification Qt/Wayland et gestes réels restante.

## v0.6.8 · Widget dédié (acceptée par l’utilisateur)

Nouveau widget Favoris Twitch · liste, catalogue Studio et aperçu passif du cache, statut/nom/avatar/catégorie/audience, clic sur un direct vers le lecteur historique existant. Aucun collecteur ni lecteur supplémentaire. Tests hors interface PASS ; Qt/Quickshell SKIP dans le conteneur. Qualification globale utilisateur communiquée le 13 décembre 2026, sans détail individuel du smoke. VERSION 0.6.8.

## v0.6.8-alpha.2 · Acceptée par l’utilisateur

Autorisation de lecture des suivis via le compte Twitch existant, import manuel paginé et fusion additive transactionnelle avec exclusions persistantes et réintégration manuelle. Préservation des groupes, de l’ordre et des lecteurs ; profils par lots de 100 via le worker existant. Tests ciblés et hors interface PASS (153 Python, 49 JS) ; gate final 77, Qt et Quickshell SKIP, recette réelle non exécutée. Résultats historiques du conteneur ; validation globale utilisateur et accord de transition le 13 décembre 2026, import réel fonctionnel. Pas de résultat individuel smoke communiqué ; voir DEV_STATE.md.

## v0.6.8-alpha.1 · Favoris partagés

Transactions locales sérialisées, migration versionnée non destructive et résolution opportuniste des identités Twitch persistées (acquis conservés). État des favoris et profils partagé par les instances QML via un service unique ; mutations sérialisées, réponses périmées écartées, sélection persistée distincte du canal de lecture de chaque widget. Les ajouts/sélections explicites conservent leur geste historique uniquement pour le demandeur ; aucune suppression ne coupe le lecteur ni ne change son canal de chat. Régressions JS et nouveau test Qt multi-instance. Ciblé Twitch et suite hors interface PASS ; gate final 77 (lint/composants Qt 6 SKIP, smoke Quickshell SKIP accepté par dérogation utilisateur sans Sway/swaymsg). Complément utilisateur du 13 décembre 2026 sur les nouvelles sources : lint PASS, composants PASS, persistance Studio INI PASS sur disque. Clôture technique sur validations cumulées ; VERSION 0.6.8-alpha.1. Gate strict non PASS, recette réelle Twitch/Wayland non effectuée. Aucun lot alpha.2. Voir DEV_STATE.md.

## v0.6.7 · Robustesse des collecteurs

Rejet des lignes JSON non objet et des valeurs CPU non numériques ou non finies avant publication ; dernière donnée valide conservée. Les messages d’erreur métier restent acceptés. Tests de régression QML simulé et protocole Python. Optimisations CPU, mémoire et cycle de vie reportées ; prochaine cible v0.7.0 après recette.

## v0.6.6.1 · Contexte IA compact

Documentation ciblée, contrats détaillés conservés sous docs/history/v0.6.6. Aucun changement métier. Suite initialement prévue, révisée en v0.6.7.

## v0.6.6 · Consolidation backend

Les collecteurs système historique et Monitoring partagent un module de lecture locale sans effet à l’import, avec leurs politiques de décodage historiques. Monitoring utilise désormais backend_protocol.emit. Les CLI, champs JSON, cadences, processus QML et politiques Twitch restent inchangés. Aucun changement de configuration.


## v0.6.5 · États visuels de Studio

Sept composants de Studio partagent StudioControlBackground.qml. Un contour de deux pixels logiques distingue le focus. La couleur du texte sur accent tient compte du contraste, notamment dans Arctic Light. Les thèmes et les aperçus du dashboard sont inchangés.

## v0.6.4 · Fenêtre Studio

Extraction de StudioHeader.qml et StudioZoomController.qml. StudioWindow conserve les dialogues, le focus et la capture de la molette. Les aperçus et les réglages existants sont inchangés.

## v0.6.3.6 · Contrôleur du chat Twitch

Extraction de TwitchChatController.qml pour la réception, la sélection du canal et les 100 derniers messages. Le contrôleur invalide la chaîne précédente dès la demande de changement, y compris lors d’un retour rapide sur la même chaîne.

## v0.6.3.5 · Contrôleur de lecture Twitch

Extraction de TwitchPlaybackController.qml. Un seul lecteur et un seul processus de résolution par widget. Conservation du repli HLS, des délais et des sorties audio et vidéo.

## v0.6.3.4 · Contrôleur des favoris Twitch

Extraction de TwitchFavoritesController.qml depuis FavoritesPage.qml. Le contrôleur reprend les deux processus existants, le tri des profils et la reprise automatique. Aucun changement de format ni de dépendance.

## v0.6.3.3 · Limites de déplacement des statistiques

Le déplacement des statistiques tient compte du zoom du dashboard et de celui du widget. Le panneau peut atteindre les quatre bords de la zone vidéo.

## v0.6.3.2 · Gestes Twitch

Glisser vers le bas depuis le bord supérieur du chat pour afficher les avatars sur toute la zone de chat. Aucun bouton d’ouverture. La grille se ferme à la sélection ou au toucher extérieur. Le tiroir général reste accessible ailleurs sur le bord supérieur.

Les valeurs passent de 14 à 18 px, le titre de 18 à 23 px, les en-têtes de 15 à 19 px et la note de 13 à 17 px. Faire glisser le titre dans toute direction. Dans le tableau, commencer horizontalement pour déplacer le panneau ou verticalement pour faire défiler les lignes. Le déplacement reste borné à la vidéo.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

Au lancement, chaque widget Twitch Favoris de la page active reprend son dernier live encore en ligne. Sinon il choisit le premier favori confirmé en direct dans l’ordre enregistré. Sans direct confirmé, il attend une sélection manuelle. Un changement de page ou une action manuelle annule la reprise en attente.

Pour déplacer les statistiques, faire glisser leur titre. Le corps reste défilable. Les gestes extérieurs restent disponibles, y compris le balayage de page. Fermer avec le bouton ou Échap. Les valeurs passent de 12 à 14 pixels logiques.

En haut du chat, tirer la poignée Favoris vers le bas ou la toucher. Toucher un avatar sélectionne la chaîne et referme le tiroir. Les directs ont un point coloré. La grille défile verticalement. Tirer la poignée vers le haut pour la refermer. La position est limitée au chat.

## v0.6.3.0 · Prototype Twitch faible latence

Dans Studio, sélectionner **Low Latency** pour Twitch Favoris, puis relancer le flux. Low et Ultra confient les segments à Streamlink. Stable reprend le chemin HLS direct de la v0.6.2.5. Le lecteur Qt, le routage audio et les gestes sont conservés.

Le contrôleur invalide la génération avant l’arrêt du processus. Un changement de chaîne ou de qualité repart du profil choisi. Une erreur, une sortie du relais ou 15 s sans image après affectation de la source déclenchent un seul passage en HLS direct pour cette lecture. La résolution garde son délai de 35 s. Les reprises du lecteur direct restent bornées. Passer sur une autre page ne coupe pas le live.

## v0.6.2.5 · Attente de la première image

Twitch Favoris affiche en tête du tableau les durées, le profil et le tampon. Les métadonnées disponibles apparaissent dès le chargement. Les FPS reçues et la taille de rendu attendent une image. Le filtre de launch.sh ignore aussi les ouvertures HTTP et HTTPS ordinaires.

## v0.6.2.4 · Diagnostic Twitch

Dans Twitch Favoris, touche la vidéo pour révéler les commandes. La roue crantée en bas à droite affiche un tableau translucide et défilable. Fermer, Échap ou un appui extérieur le referment. La lecture continue. Les valeurs sont actualisées chaque seconde pendant l’ouverture.

La recherche commence immédiatement si le résolveur est libre. Low Latency demande une analyse initiale de 1 Mio au premier essai et conserve la taille automatique aux reprises. Ultra conserve 512 Kio et Stable les réglages Qt par défaut. Le profil choisi dans Studio s’applique au prochain lancement du flux. Une analyse plus courte peut manquer des informations. En cas de coupures, comparer avec Stable. Aucun gain sur le direct ne peut être garanti.

Avec ./launch.sh et sed compatible -uE, un filtre stderr commun retire les ouvertures HTTP(S) de segments HLS et masque les URL des diagnostics FFmpeg reconnus. Les erreurs et les lignes [EdgeDeck latency] restent visibles. Le lancement direct de Quickshell contourne le filtre. Ne jamais transmettre de journaux bruts ou de liens signés.

## v0.6.2.3 · Suppr après création

Après **+ Nouvelle page** ou **+ Exemple Monitoring**, la liste défile jusqu’à la nouvelle page et Suppr la cible immédiatement. Si la création échoue, le bouton garde le focus.

## v0.6.2.2 · Focus et touche Suppr

Dans **Pages et widgets**, Suppr cible le widget sélectionné ou, à défaut, la page courante dès l’ouverture de Studio et au retour sur cet onglet. La dernière page reste protégée. Les champs de texte conservent leur comportement habituel.

## 0.6.2.1 — Thèmes indépendants et synchronisation facultative

- Deux sélecteurs dans la catégorie Thèmes. Rétablissement séparé des palettes et mémorisation du dernier choix indépendant dans studio.ini.
- Palette par fenêtre, rôles de contraste, menus de thème dimensionnés selon le zoom et correction du libellé de raccourci. Les aperçus gardent les couleurs du dashboard.
- Formulaire HTML hors ligne de 24 contrôles, tests du modèle et du contexte QML, schémas 43 à 45. Schéma 1, catalogue, services et routage inchangés.

## 0.6.2 — Modèle et confirmations de suppression

- Séparation du catalogue, de la géométrie, des options et de la validation. API de Layout.js, schéma 1, 117 types de widgets et huit thèmes conservés.
- Dialogue modal partagé, raccourcis locaux, sélection par appui long dans l’Overview et par flèches dans les favoris. La page courante reste active lors de la suppression d’une autre page.
- Préférence confirmDeletion activée par défaut, modifiable dans Interface Studio. Déconnexion et remplacement d’une configuration invalide restent protégés.
- Tests Node et scénario Qt Quick Test, deux schémas SVG. Qualification Niri à réaliser.

## 0.6.1 — Découplage des collecteurs du shell

- Extraction de DashboardRequirements et DashboardCollectors, sans changement des commandes Python ni des consommateurs. Conservation de la façade du shell, du schéma 1, du chat et des gestes.
- Tests des besoins, des parseurs, de la supervision et du câblage. Le contrôle des résumés suit désormais la règle extraite. Ajout d’un scénario Qt sur les notifications.
- Six schémas et recette dédiée. Qualification native encore ouverte.

## 0.6.0 — Consolidation du backend Twitch

- Retour utilisateur : recette v0.5.17.6 cochée 15/15 et accord de passage à 0.6.0 ; aucun journal Qt complet supplémentaire transmis.
- Extraction sans changement de protocole : `twitch_transport.py` (configuration privée, requêtes historiques), `chat_auth.py` (validation, autorisation, renouvellement et fichier de jeton), `backend_protocol.py` (JSON-lines). Les scripts historiques restent les points d’entrée de production, le collecteur conserve sa façade `load_config()` ; compte et envoi ne chargent plus EventSub, chat et profils ne chargent plus le collecteur.
- Aucun changement des API, scopes, politiques d’erreur/retry, timeouts, noms de verrous, écritures atomiques ou formats IPC/stdout. Les deux conventions HTTP restent intentionnellement distinctes. Les tests de compte visent l’autorité déplacée, sans modifier leurs assertions.
- Huit tests de frontière hors réseau : imports, JSON strict, requêtes, ressources HTTP, identité/configuration, verrou refresh, rotation fictive et CLI depuis un autre répertoire. Diagramme sombre et contrat actualisé. Aucune modification QML/JS, des thèmes, de PipeWire, du store ou de l’interface ; pas de lecteur futur. Le shell et Layout.js ne sont pas refactorisés dans ce lot ; v0.6.0 candidat à qualifier.
## 0.5.17.6 — Faders allégés et vumètres stéréo

- Les sept sabots existants conservent leurs identifiants, leurs formes et leur course ; retrait des contours/ombres noirs et rail pro dérivé du thème. Nouveau choix opt-in `soft-b` (Épuré — B), rail 14–18 px et poignée compacte. Le vumètre utilise les mesures individuelles de `PwNodePeakMonitor.peaks` et la carte capturée `channels`, avec un seul moniteur par piste visible. FL/FR : deux colonnes de 14 segments, MONO : une colonne M, AUX/surround/inconnu ou mesure incohérente : indisponible. Aucune duplication ni nouveau flux de capture ; garde de compatibilité historique conservée. Schéma 1, routage, volumes, mute et gestes inchangés. Qt/PipeWire réel à qualifier.
- Retour utilisateur : validation visuelle de la v0.5.17.5 non documentée par un nouveau journal Qt ; demande explicite de garder les designs et ajouter B. Les tests de la version précédente restent à exécuter.
- Documentation : reproduction des deux schémas de la spécification, maquettes statiques et planche originale A–F historique.

## 0.5.17.5 — Lisibilité de la sélection audio du tiroir

- Retour utilisateur v0.5.17.4 (VERSION confirmé) : Qt 6.12.1, 28 PASS, 1 FAIL (largeur du popup audio à 150 %), 2 SKIP audio isolés ; effacement Unicode réel PASS, clavier PASS, pas de boucle signalée. Le sélecteur Studio est jugé bon visuellement ; le tiroir Studio présente des cases natives trop petites.
- `StudioTrackCheckBox` remplace exclusivement les cases de sélection des pistes de `DrawerSettings`. Ligne de 44 px logiques minimum, indicateur de 24 px, police 15 px, surface sélectionnée et focus visibles, palette Studio. Le zoom existant s'applique une seule fois ; sémantique native, clés, sélection, ordre et sauvegarde inchangés.
- Test popup : prise en compte du plafond de largeur de la fenêtre effective et attente de l'ouverture/placement avant mesure et clic ; assertion de largeur et sélection conservées. Cause exacte de l'échec 0.5.17.4 non reproduite localement, pas de modification du popup de production. Nouveau test Qt de la case (zoom, clic sur la ligne, clavier, désactivation, actualisation externe). Runtime à qualifier.
- Maquette sombre de la sélection du tiroir intégrée ; pas de changement du mixeur, du backend, du chat, de PipeWire ni du schéma 1.


## 0.5.17.4 — Finitions UX Studio et clavier Unicode

- Retour utilisateur : VERSION 0.5.17.3, Qt Quick Test 6.12.1 : 27 PASS, 0 FAIL, 2 SKIP audio isolés, aucune boucle de binding signalée, INI PASS. Le nom du dossier v0.5.17 ne détermine pas sa version. Le clavier v0.5.17.2 était visible sur le XENEON ; l’indicateur de page recouvrait Espace et la liste audio était trop petite.
- Studio : popup audio dimensionné selon le zoom réel du canvas (75–200 %), largeur du champ à l’échelle de l’overlay bornée par la fenêtre, options de 44 px logiques, police 13 px identique au champ, barre de défilement élargie, coche de la destination active et contraste StudioPalette. Aucun changement de route ou de store.
- Clavier Twitch : hauteur cible 162 px (178 avant), fond à 60 % (82 avant), touches au repos à 88 % d’alpha du fond ; texte et icônes non atténués, accent de thème pour modes actifs. Géométrie stable de v0.5.17.3. Indicateur de pagination masqué uniquement lorsque le clavier d’un widget Twitch actif est visible, restauré à la fermeture ; préférence globale non modifiée.
- Effacement virtuel : le signalement espace → caractère de remplacement → disparition de l’emoji est compatible avec une paire UTF-16 scindée. `ChatDraft.js` calcule explicitement les bornes, préserve les paires et séquences emoji courantes (variantes, accents combinés, modificateurs, drapeaux et ZWJ). L’espace ajouté par une réaction reste un caractère séparé. Sélection et position du curseur conservées selon l’éditeur Qt ; pas de changement au clavier physique, ni au worker. Ce helper ne constitue pas un segmentateur Unicode universel.
- Tests JS de l’effacement et tests Qt de l’éditeur réel, des états actifs et du popup audio au zoom 150 % ; runtime à confirmer sur Arch. Nouvelle comparaison du sélecteur reproduite du chat, sur fond noir, avec pictogrammes approximatifs. Aucun nouveau bus, aucune modification du backend, des huit thèmes, du schéma 1 ou des lecteurs.

## 0.5.17.3 — Correctif ciblé du clavier virtuel

- Retour Qt 6.12.1 : 26 PASS, 1 FAIL, 2 SKIP ; deux boucles `implicitWidth` et saisie incorrecte après passage numérique (journal dans un dossier nommé v0.5.17, contenant les nouveaux tests v0.5.17.2).
- Géométrie du clavier indépendante des tailles implicites : rangées et emplacements stables, libellés mis à jour sans recréation, réactions dimensionnées depuis la largeur disponible. Aucun changement de disposition, palette, fond, contrôleur, envoi ni audio.
- Test Qt : surveillance des warnings avant instanciation, contrôle des centres des touches, bascule lettres/chiffres/symboles puis retour et comparaison des caractères saisis. Garde Python statique. Runtime réel à confirmer.


## 0.5.17.2 — Harmonisation ergonomique (audio et chat Twitch)

- Retour utilisateur : le bouton Lecteurs et son dialogue générique sont refusés ; suppression des deux points d’entrée et du composant `AudioPlayerControls.qml`. Le registre Qt, les commandes par wid, les lecteurs et les routes persistantes restent intacts. Le mixeur et le tiroir contrôlent uniquement les pistes natives ; Studio reste l’espace de configuration.
- `StudioAudioRoute` habille le sélecteur, l’indicateur, les options et le popup selon StudioPalette ; pas de changement de store, de choix de destination ni de schéma.
- Twitch Favoris : `ChatComposer` conserve un seul worker, OAuth, identité, réponse, limite 500, refus et brouillon. `ChatComposerBar` est un pied de chat non modal ; `VirtualKeyboardOverlay` couvre la largeur de la vidéo en bas, fond de thème à 82 %, touches DeckButton opaques, AZERTY / majuscules / chiffres-symboles / réactions / espace / effacement. Aucun envoi sans action explicite ; changement de canal/compte réinitialise, sortie de page/Overview/masquage du chat ferme le clavier sans effacer le brouillon pour le même contexte. Aucun nouveau lecteur, thème ou paquet.
- Tests JS et Python, tests Qt isolés des deux vues (contrôleur fictif, aucun envoi), recette tactile et contrôle de géométrie réels requis. Trois SVG sombres : responsabilités (reproduction), inspecteur (maquette statique), nouveau layout (schéma conceptuel). L’ancien diagramme Lecteurs est historique.

## 0.5.17.1 — Correctif de démarrage et illustrations sombres

- Retour Arch v0.5.17 : échec du chargement de `RoutedAudioOutput.qml`, `Non-existent attached object` ligne 22. Import explicite `QtQml` pour `Component.onCompleted` et `Component.onDestruction`, sans changement de leur logique. L’avertissement Qt 6.12.0/6.12.1 reste indépendant.
- Garde Python exécutée même sans Node ; le diagnostic devient fatal pour le smoke. Test Qt du cycle de vie déjà présent, à exécuter sur Arch.
- Les 23 SVG documentaires, y compris les schémas historiques de la galerie, conservent leur géométrie et passent sur fond noir #0d0d0d avec texte clair. Contraste adapté ; les maquettes restent des reproductions. Pas de changement des thèmes de l’application, du mixeur, du schéma ou du routage.

## 0.5.17 — Commandes des lecteurs dans le mixeur et fidélité des illustrations

- Retour utilisateur v0.5.16 : recette cochée 11/11 (déclaration utilisateur, pas de nouveau journal complet). Volume/mute individuels par wid via les véritables `RoutedAudioOutput` déjà montés ; registre transitoire, refus des handles ambigus ou absents, retrait lors de la destruction/changement d’identité. Le bouton Lecteurs du mixeur et du tiroir ouvre une commande logique distincte des pistes natives ; volume Twitch passe par `saveVolume`, mute volontaire reste séparé de la protection. Aucun nouveau flux, sink, moniteur, modification de clés, ordre, filtres, gestes des pistes, JSON ou graphe externe.
- Pas de nommage PipeWire forcé : Qt ne fournit pas de propriété publique appropriée ; les nœuds génériques ne sont pas attribués par heuristique. La preuve du routage réel reste le graphe PipeWire.
- Les 18 schémas techniques de la galerie sont reproduits à partir des coordonnées et couleurs du chat, avec deux nouvelles illustrations (maquette v0.5.16 et architecture v0.5.17). Les maquettes interactives restent approximatives en statique ; les DOT antérieurs sont historiques, non sources des nouveaux SVG. Les captures privées ne sont pas incluses. Règle de fidélité dans AGENTS ; rendu et liens vérifiés.
- Tests JS de registre, contrôles isolés, refus et raccordements, tests Qt du cycle de vie fournis ; runtime réel non exécuté dans l’environnement de livraison.

## 0.5.16 — Sélection et persistance audio, documentation illustrée

- Inspecteur Twitch Favoris / Vidéo locale : destination existante, défaut système, statut de perte et sélection par wid ; aucun changement des quatre onglets, des contrôles volume/mute ou des lecteurs.
- `DashboardStore.setAudioRoute` est l’unique mutation pour Studio et IPC ; champ facultatif `audioDeviceId` encodé Qt dans chaque widget, schéma 1 conservé. Ancien layout sans champ = défaut, ID explicite malformé = chargement suspendu par le mécanisme historique, ID valide mais absent = mute de protection. Pas de nouveau bus, de fichier de configuration ni de dépendance.
- Retour v0.5.15 : ports FL/FR de Quickshell liés à medias FL/FR, catalogue Qt de 14 sorties ; le nom natif reste générique. Ce retour ne qualifie pas deux lectures simultanées.
- Illustrations vectorielles reconstituées à partir des schémas/maquettes du chat, SVG et sources `.dot` avec liens Markdown au bon endroit ; historique abandonné isolé. Règle permanente dans AGENTS.
- Tests de validation/round-trip, mutation du store, refus, catalogue et sélection ; runtime réel et sauvegarde physique à confirmer sur Arch.

## 0.5.15 — Routage individuel vers les sorties existantes

- Changement de périmètre demandé : aucun null sink, ni administration de bus. Les routes de session sont indexées par `wid`, avec modèle de widgets et catalogue Qt uniques ; `players` expose `target: widget:<wid>`, label, page et diagnostic. Les anciennes commandes par rôle restent possibles si une seule instance correspond ; une ambiguïté est refusée. Suppression du widget : retrait de la demande, sans toucher les autres. Aucun changement du store ou du schéma 1.
- Chaque lecteur Qt existant conserve son AudioOutput. En cas de disparition d’une destination explicite, demande conservée, `unavailable-muted` et mute de protection séparé du mute volontaire ; comportement réel à qualifier. Aucun déplacement de nœud, aucune action sur les bus externes.
- Qt 6.12 AudioOutput ne fournit pas de propriété publique pour nommer le nœud natif ni imposer FL/FR ; ces points restent à étudier, pas de nouveau moteur ou dépendance. Twitch Favoris reste unique ; plusieurs vidéos possibles. Musique et YouTube futurs.
- Tests JS de l’identité, rejet des requêtes ambiguës, suppression et perte de cible ; test Qt de trois lecteurs sans source et de l’indépendance des mutes, à exécuter sur Arch. Pas de preuve de routage physique dans l’environnement de livraison.

## 0.5.14.1 — Correctif des identifiants Qt

- `QAudioDevice.id` est un QByteArray exposé comme ArrayBuffer en QML : conversion sans perte en `hex:` + octets hexadécimaux, ou `text:` + chaîne pour les backends à identifiant texte. Même encodage pour catalogue, recherche, état sélectionné et reconnexion. ID vide/inconnu refusé (sauf reset explicite). Objet Qt original fourni à AudioOutput.
- `selectedDescription` ajouté au bilan IPC pour faciliter le contrôle de la cible. Aucun déplacement de flux externe, aucune modification de PipeWire, WirePlumber ou QPWGraph. Le retour utilisateur montre `id:{}`, un déplacement pactl refusé et un contournement QPWGraph fonctionnel au niveau du graphe : Quickshell → medias → medias_headphones. Routage Qt natif encore à qualifier.
- Tests JS avec vrais ArrayBuffer, octets nuls/non UTF-8, objets recréés et libellés identiques ; tests Qt synthétiques et catalogue réel si disponible. Pas de changement des lecteurs, du store, du mixeur, ni du schéma 1.

## 0.5.14 — Prototype de sélection des sorties Qt

- Service unique `AudioRoutingService` et catalogue `MediaDevices`, distincts de la découverte PipeWire. Adaptateur `RoutedAudioOutput` pour les lecteurs Twitch Favoris et vidéo locale, mêmes MediaPlayer, volume/mute et gestes.
- IPC local `audioOutputs`, `audioRoute`, `audioReset` : affectations par rôle pour la session, identifiants Qt exacts, requête invalide rejetée ; défaut système au démarrage. Débranchement : fallback défaut signalé, requête conservée, restauration si le même ID réapparaît. Aucun changement de sortie globale.
- Pas de bus, de stockage de route ni de nouvel onglet. Tests JS du résolveur et du raccordement, Qt Quick Test sans lecture ; recette de deux flux réels et hotplug à faire sur Arch.
- Retour utilisateur v0.5.13.1 « c bon next », recette audio et persistance cochées, absence d’avertissement QSettings non cochée ; ne pas assimiler à un gate complet.

## 0.5.13.1 — Correctifs Studio après démarrage Arch

- Préférences Studio : `StudioPreferences.qml` conserve `studio.ini`, catégorie Studio et deux clés existantes ; chemin converti en URL locale avec encodage par segment. Aucun identifiant global Qt ni migration.
- Catalogue : conversion booléenne explicite des trois indicateurs graphiques optionnels. Les widgets sans indicateur restent non graphiques, aucun changement de rendu voulu.
- Test Qt des préférences avec INI privé préexistant, modification, destruction/recréation et vérification indépendante sur disque ; test JS du calcul d’URL et des booléens. Exécution Qt réelle à confirmer.
- Retour Arch v0.5.13 : configuration chargée, avertissement de compilation Quickshell 0.3.2-1 contre Qt 6.12.0 alors que Qt 6.12.1 est installé ; problème système indépendant, aucun paquet modifié. Recette audio encore non confirmée.


## 0.5.13 — Extraction du service audio

- `modules/audio/AudioService.qml` (Scope non visuel) devient propriétaire unique de la découverte PipeWire, du PwObjectTracker, du filtrage et de la stabilisation du catalogue ; initialisation et changements réactifs conservés. Le shell expose le même tableau via alias `audioNodes` et délègue `audioKey(node)`.
- Mixeur, tiroir, Studio, lecteurs, `core/Audio.js`, clés, ordre, volume/mute et garde MONO/FL-FR inchangés. Aucun bus virtuel, sélection Qt, réglage ou paquet ajouté. Schéma 1 inchangé.
- Nouveau test `test_audio_service.js` (simulation des expressions réelles et raccordement statique), test des vumètres déplacé vers le nouveau propriétaire ; recette PipeWire réelle requise. Voir `docs/VALIDATION.txt`.

## 0.5.12.1 — Correctifs QA après qualification Arch

- Node.js facultatif sur le poste : suites JS SKIP si absent, autres étapes exécutées ; le gate strict affiche un bilan et donne priorité à FAIL sur SKIP. Même comportement pour les tests ciblés.
- Priorité aux outils Qt 6 ; vérification de la version de qmllint, option `--ignore-settings` conditionnelle, identification QtTest 6 dans la sortie du runner.
- Comptes : largeur implicite du Dialog explicite (350 px de contenu + paddings), indépendante du texte ; test Qt renforcé avec `failOnWarning`, ouverture et annulation. Validation réelle du correctif encore requise.
- Fermer les réponses HTTP consommées dans les workers et tests, conserver la responsabilité du caller pour les exceptions propagées ; aucun changement de stratégie OAuth, de retry ou des verrous.
- Arch v0.5.12 : Python 3.14 98/98, lint et Qt Quick Test PASS avec avertissements, smoke SKIP faute de Sway. Aucun nouveau paquet. Voir `docs/VALIDATION.txt`.

## 0.5.12 — Outillage de validation Qt et démarrage

- Gate automatisé strict `scripts/test-release.sh` ; sous-commandes `lint`, `components`, `smoke`, `all` avec statuts 0/1/77.
- qmllint sur les sources, Qt Quick Test du vrai panneau Comptes avec compte fictif, smoke test Quickshell sur Sway headless à deux sorties avec HOME/XDG/D-Bus privés et IPC d’arrêt. Aucun test matériel ni widget actif dans ce smoke.
- Dix tests Python de l’outillage, sans modification de la logique applicative. Dépendances QA facultatives uniquement, aucune installation automatique.
- Tests hors interface verts ; contrôles Qt/Quickshell non exécutés dans l’environnement de livraison faute d’outils. Voir `docs/VALIDATION.txt` et `docs/qa/QML_VALIDATION.md`.

## 0.5.11 — Consolidation documentaire

- Architecture actuelle et cible séparées ; README et passation recentrés ; contrats, QA, sécurité et roadmap audio documentés.
- Documents remplacés conservés intégralement dans `docs/history/v0.5.10/`. Contextes de modules actualisés sans retirer leurs détails historiques.
- Bus virtuels PipeWire, sélection Qt par lecteur et futur onglet Audio : spécification uniquement, aucune implémentation.
- Aucun changement fonctionnel, de dépendance, de schéma, de test existant ou de ressource ; `VERSION` incrémenté. Voir `docs/VALIDATION.txt`.

Les versions historiques résument les modifications annoncées et/ou présentes dans les archives. Elles ne constituent pas une certification de fonctionnement sur le matériel cible. Les notes d'origine disponibles sont dans `docs/history/v0.2/` ; certaines anciennes versions n'avaient pas de note distincte.

## 0.5.10 — Correctif de démarrage QML

**v0.5.10 — Correctif de démarrage QML.** Base exclusive v0.5.9. Dans `studio/AccountSettings.qml`, la largeur de contenu de 350 px logiques est définie sur le `Dialog` (`contentWidth`), et non sur `Text.implicitWidth` (lecture seule). Le retour à la ligne et la confirmation de déconnexion sont conservés. Aucun changement de backend, de compte, de thème, de schéma 1 ni de dépendance. Test de régression statique dans `test_twitch_account.js` ; chargement Quickshell et rendu du dialogue à confirmer sur le poste.

## 0.5.9 — Comptes et intégrations

- **v0.5.9 — Comptes et intégrations.** Base exclusive v0.5.8 ; v0.5.1 reste figée. Studio Minimal ajoute le quatrième onglet Comptes, navigation Twitch/YouTube puis OBS Studio/Autres outils ; seul Twitch est implémenté, les autres panneaux sont informatifs. `core/TwitchAccount.qml` est un service unique ; `backend/twitch_account.py` expose uniquement l’identité vérifiée via OAuth validate, les droits lecture/écriture et le code utilisateur temporaire. Réutilise `chat-token.json` existant, fichier 0600, et `twitch.json` sans migration ni modification du schéma 1. Connexion/changement via code d’appareil, annulation et actualisation ; déconnexion locale confirmée, sans révocation distante. Configuration initiale de l’application Twitch (si absente) reste `python3 backend/configure_twitch.py`. Les deux workers EventSub sont suspendus durant une mutation et reprennent après vérification ; le lecteur reste actif. Verrous compte, workers et refresh ; un envoi déjà commencé peut se terminer avant le changement, les nouveaux sont bloqués. Le composeur affiche le pseudo et exige l’identité vérifiée ; `chat_send.py` refuse un identifiant attendu différent du jeton. Brouillon/réponse effacés lors d’un changement de compte ; aucun envoi automatique. Aucun nouveau paquet. Tests OAuth simulés ; rendu QML, autorisation réelle et reconnexion Wayland à vérifier.
- Tests unitaires et simulations du service, verrouillage des envois et géométrie à quatre onglets.

## 0.5.8 — Chat Twitch interactif

- Chat interactif Twitch Favoris : bouton Écrire un message en pied de chat, popup de saisie avec clavier AZERTY tactile (majuscules, chiffres, symboles), raccourcis emoji/emotes, appui long ou clic droit sur un message pour répondre/réagir/copier. Les réactions sont des réponses avec emoji/emote à confirmer, pas des réactions natives attachées au message. EventSub conserve le vrai message_id et le nom du parent ; envoi Helix via un worker ponctuel distinct, entrée JSON sur stdin, user_id issu du jeton, validation du login, limite 500 caractères et réponse is_sent. Aucun renvoi automatique, aucun écho local, brouillon conservé en cas de refus et effacé au changement de chaîne ; résultat obsolète ignoré. Le chat autonome et TwitchPage restent en lecture seule et affichent les réponses. L’autorisation historique lecture seule reste valide ; pour écrire, arrêter EdgeDeck puis lancer python3 backend/chat.py authorize --write et relancer EdgeDeck. Scopes user:read:chat + user:write:chat ; aucun scope de modération ni catalogue personnel d’emotes. Aucun paquet supplémentaire, schéma 1, lecteur unique inchangé. Runtime QML/Wayland et OAuth réel non validés.

## 0.5.7 — Barre Twitch au bord et visibilité configurable

- Barre Twitch ancrée à Y=0 au bord du widget (au lieu de 14 px avec une bande de 18 px et la barre à taille normale) ; espace sous barre réduit à 1 px. La bande globale conserve sa hauteur, sauf priorité tactile à la barre ancrée visible dans son empreinte : les 3 px supérieurs du canvas restent réservés aux gestes globaux, le reste de la bande hors barre est inchangé. Le bouton Overview se décale à gauche si son emplacement chevauche la barre. Nouveau booléen local `twitchToolbarEnabled` (true par défaut) dans Studio → Pages et widgets → Twitch Favoris → Inspecteur → Twitch View — Barre flottante. Désactivée, elle reste masquée même après tap ou modification, menus fermés et espace chat libéré ; le lecteur continue. Réactivation ou changement de contour, opacité, latence, thème effectif réaffiche la barre sur la page active, relance 1500 ms hors ancrage et conserve l’ancrage. Le curseur d’opacité transmet un aperçu temporaire au dashboard pendant le glissement, suspend le cooldown, sauvegarde au relâchement/au clavier et efface l’aperçu en quittant l’édition. Le reset local réactive la barre. Schéma 1, aucun nouveau paquet, pas de changement de lecteur, services ou Audio. Runtime QML/Wayland non validé.
- Régression : masquage forcé, réapparition sur changement, preview non persistante, géométrie à Y=0, zones tactiles et placement Overview.

## 0.5.6 — Réglages locaux et fermeture du menu Twitch

- Base exclusive v0.5.5. Le menu « … » se ferme au clic/tap hors de son panneau dans le widget Twitch : une MouseArea temporaire au-dessus de la barre et sous les menus consomme ce premier clic, sans déclencher le contrôle sous-jacent. Les gestes globaux prioritaires restent hors de cette couche. Le cooldown de 1500 ms reprend hors ancrage ; en ancrage, la barre reste visible. Studio → Pages et widgets → Twitch Favoris → Inspecteur → Twitch View — Barre flottante : contour extérieur et opacité du fond (0–100 %, défaut 90 %, pas 1 %, aperçu passif pendant le glissement, sauvegarde au relâchement/au clavier, reset local). L’opacité ne touche ni les boutons, ni les icônes, ni le contour ni le fondu d’automasquage. Migration du réglage global `twitchToolbarShowBorder` de v0.5.5 vers la propriété locale du widget existant ; une valeur locale explicite prévaut. La nouvelle propriété `twitchToolbarOpacity` et le contour sont normalisés et stockés par widget ; schéma 1 conservé. Aucun changement de lecteur, services, géométrie, ancrage, Audio ou dépendance. Runtime Qt/Wayland non validé.
- Régression : migration/priorité locale, bornes du curseur, persistance, indépendance du fond, couche de fermeture et reprise du timer dans les deux modes.

## 0.5.5 — Barre Twitch compacte et contour facultatif

- Base exclusive v0.5.4. Barre Twitch ancrée remontée : seul le padding décoratif peut chevaucher la bande de gestes globale. La position Y est calculée à partir du bord inférieur de cette bande dans les coordonnées du widget, moins le padding responsive, avec un minimum de 1 px et un bornage au widget. Avec une bande de 18 px et la barre à taille normale, Y passe de 22 à 14 px ; l’écart sous la barre passe de 4 à 2 px (10 px récupérés au total). Hors ancrage, la position minimale et le cooldown de 1500 ms sont inchangés. Nouveau réglage global `twitchToolbarShowBorder` (true par défaut) dans Studio → Réglages globaux → Boutons, aperçu passif et reset de famille. Il masque uniquement le contour extérieur de la barre, en mode flottant et ancré, sans modifier le fond, les boutons, leur taille ni les gestes. Schéma 1, aucun nouveau paquet. La zone globale de gestes reste réservée ; le rendu tactile réel est à confirmer.
- Tests de position, migration, sauvegarde, reset et indépendance du contour dans les suites Twitch, Design et Studio.

## 0.5.4 — Barre Twitch ancrée responsive

- Base exclusive v0.5.3. Barre Twitch responsive : ancrée, elle reste entièrement dans le chat (marges de 8 px lorsque possible) et se recalcule au changement de split. Largeur maximale 472 px ; sélecteur visible si les éléments tiennent à leur taille normale (414 px utiles au minimum, dont 110 pour le sélecteur). Sinon, les six boutons et la poignée restent visibles dans une barre compacte de 300 px maximum. En dessous de 300 px utiles, boutons, poignée, marges, espacements et hauteur diminuent proportionnellement. Les menus gardent jusqu’à 340 px et se décalent vers la gauche si nécessaire ; le menu Réglages donne accès aux favoris lorsque le sélecteur est masqué. Hors ancrage, la barre reprend la largeur historique et le délai de 1500 ms (mode compact aussi si le widget lui-même est trop étroit). Aucun changement du lecteur, du store, du schéma, des services ni de Studio.
- Tests de géométrie et de redimensionnement dans `test_favorites_toolbar.js` ; rendu tactile à valider.

## 0.5.3 — Ancrage de la barre Twitch au chat

- Base exclusive v0.5.2. Ancrage magnétique de la barre Twitch au relâchement de la poignée : position à 24 px au plus du bord supérieur autorisé et recouvrement d’au moins 60 % de la plus petite largeur (barre/chat). La barre se centre au-dessus du chat avec bornage au widget ; les six points prennent la couleur d’accent. `chatAnchored` mémorise l’intention pendant la vie du widget ; `toolbarPinned` est actif uniquement si le chat est visible. Le timer de 1500 ms est arrêté en ancrage ; tap vidéo ne masque pas la barre ancrée, mais ferme les menus. Déplacement hors zone ou masquage du chat réarme le délai ; réafficher le chat sans déplacement restaure l’ancrage. Changement de split suivi automatiquement ; page inactive et Overview masquent toujours la barre. Aucun changement de lecteur, services, Studio, Audio, schéma ou dépendance. Runtime tactile à confirmer.
- Tests étendus dans `test_favorites_toolbar.js`.

## 0.5.2 — Barre Twitch mobile et automasquage

- Base exclusive v0.5.1, figée et conservée. Barre Twitch déplaçable par poignée à six points (28 × 40 px), position temporaire par instance et bornée au widget sous la bande globale. Automasquage après 1500 ms libres, chat affiché ou masqué, fondu 180 ms et entrées désactivées dès le masquage. Tap vidéo pour afficher/masquer ; le premier tap ferme les menus ouverts. La minuterie est explicitement relancée après les interactions, arrêtée pendant les menus, boutons, volume, pan, pincement, split, swipe et déplacement. Les menus suivent la barre et s’ouvrent au-dessus si nécessaire. L’en-tête du chat ne réserve de place que lorsque la barre visible recouvre sa zone haute. Aucun changement de lecteur, services, API Twitch, Studio, Audio ou schéma 1.
- Tests de régression dans `test_favorites_toolbar.js` ; runtime Qt/Wayland et tactile physique à confirmer.

## 0.5.1 — Compatibilité des vumètres PipeWire

- Base exclusive v0.5.0. Le moniteur natif Quickshell 0.3.2 ne permet pas de choisir le format de capture. Pour éviter les erreurs de correspondance des canaux (AUX0–AUX3 contre FL/FR notamment), `AudioLogic.peakChannelsSupported` autorise uniquement MONO ou la paire FL/FR, après initialisation du nœud. Les autres cartes de canaux (AUX, surround, inconnues ou vides) ne déclenchent pas de capture ; le vumètre affiche un tiret à la place, sans changer la largeur, les contrôles ni le routage de la piste. La compatibilité est réévaluée si les canaux changent. Ce garde-fou conservateur ne fournit pas de mesure AUX/multicanal et ne garantit pas toutes les négociations PipeWire sur le poste. Aucun changement de Studio, des thèmes, du store ou du schéma 1.
- Régression : carte AUX0–AUX3, AUX mono/stéréo, surround, canaux vides/inconnus, mono et stéréo, cycle de vie, visibilité et commandes inchangées.

## 0.5.0 — Studio Minimal

- Base exclusive v0.4.11, conservée intacte. Refonte circonscrite à la fenêtre Studio ; aucun changement de `shell.qml`, du store, des services, du backend, des pages du dashboard, des widgets ou de leurs décors.
- Palette graphite et menthe dédiée à Studio, contrôles minimalistes, statut de sauvegarde en pied de fenêtre ; trois onglets fixes, correctif de hauteur, zoom et capture de la molette conservés. Les aperçus utilisent toujours le thème effectif du dashboard.
- Pages et widgets : trois panneaux redimensionnables, catalogue visuel filtrable sous l’aperçu, inspecteur contextuel et sections repliables (dont monitoring). Actions et éditeurs numériques historiques conservés.
- Réglages globaux : huit catégories, navigation latérale et défilements indépendants ; aperçus contextuels, réinitialisations par catégorie et actions de reset historiques conservées. Aperçu audio avec les composants partagés, les sept sabots, la largeur et les vumètres simulés, sans mesure ni action sur le son réel.
- Tiroir : sélection de pistes séparée des réglages de coque, aperçu passif suivant la source, le nombre et l’ordre des pistes visibles, le thème, la largeur, le contour et le rayon en cours d’édition. Les sources non Audio sont schématiques.
- Schéma 1 et dépendances inchangés. Nouvelle suite `test_studio_minimal.js` pour couverture des catégories, isolation des aperçus, périmètres des resets et géométrie simulée. QML, rendu et gestes réels restent à valider sur le poste.

## 0.4.11 — Vumètres audio en temps réel

- Base exclusive v0.4.10. Vumètre de crête segmenté à droite de chaque fader (12 segments, 7 px logiques, vert/jaune/rouge, extinction au silence et en muet). `PwNodePeakMonitor` natif Quickshell 0.3.2 mesure le signal, pas le réglage de volume ; l’échelle visuelle n’est pas calibrée en dBFS. Mesure uniquement pour les pistes affichées, dans la zone défilante visible, sur le widget actif ou le tiroir ouvert ; désactivée en muet. Aucun échantillon stocké ni envoyé. Les flux techniques du moniteur sont exclus du catalogue des pistes, dont le tableau reste stable lorsque seuls ces flux changent. `audioPeakMeter` (true) : interrupteur dans Apparence → Réglettes. Aucun changement de largeur de colonne, de course, de zone de volume, de tri ou de sélection. Schéma 1, aucun nouveau paquet pour Quickshell 0.3.2. Runtime PipeWire et QML à valider.
- Tests `test_audio_peak_meter.js` ; documentation de l’API : https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Pipewire/PwNodePeakMonitor/.

## 0.4.10 — Réordonnancement des pistes et tiroir adaptatif

- Base exclusive v0.4.9. Appui prolongé (450 ms) sur le nom d’une piste, glissement horizontal et sauvegarde au relâchement. Piste déplacée visuellement, cible accentuée, défilement automatique aux extrémités. Les gestes courts de navigation et de volume restent distincts ; annulation sur interruption/changement de modèle.
- Ordre indépendant pour chaque widget Audio de page et pour le tiroir, clés PipeWire historiques, conservation des pistes absentes et ajout des nouvelles en fin ; clés identiques ne peuvent pas être distinguées durablement. Retour à l’ordre automatique du tiroir dans Studio.
- Tiroir Audio : largeur de la coque adaptée au nombre de pistes affichées, à la largeur des colonnes et aux marges. Minimum 160 px (220 px à vide), plafond 1000 px et marge écran de 32 px ; défilement si nécessaire. Hauteur, faders, raccords et autres widgets inchangés.
- Schéma 1, aucune dépendance nouvelle. Tests de migration, réordonnancement, géométrie, gestes simulés et raccordements. Rendu et tactile réels à vérifier.

## 0.4.9 — Icônes Son/Muet et largeur des pistes audio

- Base exclusive v0.4.8. `AudioMuteButton` remplace le libellé Son/Muet du mixeur par les pictogrammes SVG haut-parleur avec ondes ou croix. Teinte d’accent par défaut pour le son actif, atténuée pour le muet, taille/poids des icônes et style des boutons partagés. Même zone tactile de 28 px de haut, action mute et focus ; libellé accessible et infobulle.
- `audioStripWidth` (0 = Auto historique, 70–150 px = largeur fixe de la colonne complète) est validé par `Layout`, transmis par le thème effectif et appliqué aux pages et au tiroir. Curseur et aperçu interactif sans action PipeWire dans Apparence → Réglettes ; sauvegarde au relâchement/clavier et retour Auto. L’épaisseur de piste, les sabots et les gestes ne changent pas. Les positions de scroll sont bornées lors d’un redimensionnement.
- Schéma 1, huit palettes, sélection du tiroir et services préservés. Tests de migration, dimensions, scroll et mute simulé ; aucun nouveau paquet. Runtime QML/PipeWire/tactile à valider.

## 0.4.8 — Sélection des pistes audio du tiroir

- Base exclusive v0.4.7. Studio → Tiroir : sélection personnalisée des pistes PipeWire, accessible uniquement lorsque la source effective est Audio. Mode automatique par défaut (mixeur global ou filtres du widget de page).
- `drawerAudioSelection` : chaîne vide = automatique ; tableau JSON de clés = sélection explicite, y compris `[]`. Réglage facultatif sauvegardé par le store, maximum 512 clés. La sélection personnalisée remplace uniquement les filtres du tiroir, sans modifier les volumes, le routage ou les widgets de page.
- Liste dynamique à deux colonnes, sélection/désélection globale, pistes absentes mémorisées, noms homonymes distingués par leur clé lorsque possible. Les nouvelles pistes ne sont pas ajoutées automatiquement ; désactiver le mode personnalisé efface la liste. Hauteur du panneau Studio adaptée au nombre de pistes ; gestes et design du tiroir inchangés.
- Tests migration, persistance, hotplug simulé, isolation des pages et raccordements. Aucune dépendance ; runtime Qt/PipeWire à valider.

## 0.4.7 — Mixeur du tiroir étiré et défilement tactile

- Base exclusive v0.4.6. Dans le tiroir Audio seulement, hauteur maximale 350 px logiques (320 auparavant), marge de sécurité 8 px, suppression de la rangée de flèches et réduction du padding interne de 8 à 4 px. La zone libérée est attribuée aux faders.
- Sabots verticaux : enveloppe maximale 44 px de haut (56 auparavant), largeur proportionnelle, centre et course recalculés. Anciens sabots 30 × 18 au lieu de 34 × 20 dans le tiroir uniquement. Les modèles et dimensions en page et Studio sont conservés.
- Défilement horizontal par Flickable sur le fond/les pistes ; sur la réglette, l’axe verrouillé horizontal déplace le contenu avec bornes, le vertical règle le volume, le tap reste validé au relâchement. Aucun changement de page depuis le tiroir. Barre de défilement conservée ; flèches et swipe de page inchangés hors tiroir. Aucun nouveau service ni migration. Runtime tactile à vérifier.

## 0.4.6 — Faders verticaux

- Base exclusive v0.4.5. Trois faces SVG reproduisent la maquette validée : Studio Pro, Aluminium Minimal, EdgeDeck Precision. Piste sombre, onze graduations latérales et trait de position centré. Precision utilise l’accent du thème.
- Face verticale fixe 30 × 50 px (32 × 50 pour Precision), enveloppe 34 × 56 ; réduction proportionnelle si nécessaire, course recalculée et zone tactile conservée. Les quatre modèles historiques conservent leurs dimensions, forme et teinte configurables.
- Sept aperçus sélectionnables dans Studio, choix sauvegardé dans sliderHandleStyle, défaut Original et schéma 1 conservés. Aucun nouveau service ni dépendance. Rendu réel à valider.

## 0.4.5 — Rayon du tiroir et poignées de mixage

- Base exclusive : v0.4.4. Curseur rayon 0–80 px logiques (14 par défaut), borné par la marge et la hauteur ; aperçu à demi-échelle et sauvegarde au relâchement. Raccord et contour indépendants.
- Réglettes Audio : choix de poignée Original, Console, Aluminium ou Caoutchouc rainuré ; dégradés, reliefs et stries purement visuels, forme et teinte existantes, dimensions 34 × 20 et course inchangées. Aperçus verticaux sélectionnables, reset dédié et global.
- Schéma 1 ; tests migration, bornes, tracés Canvas, intégration et non-régression. Runtime QML/Wayland à vérifier sur le poste.

## 0.4.4 — Contour du tiroir facultatif

- Base exclusive : v0.4.3. Studio → Tiroir → Forme de la coque : « Afficher le contour de la coque » (`drawerShowBorder`, true par défaut). Le double liseré est masqué dans les deux formes sans modifier le fond, les épaules, les marques, la poignée ou les zones tactiles. Aperçu actualisé avec les mêmes composants ; sauvegarde automatique, reset global et schéma 1 conservés. Tests de migration, persistance, tracé Canvas simulé et raccordements. Aucune nouvelle dépendance.

## 0.4.3 — Personnalisation étendue et raccord du tiroir

- Base exclusive : `edgedeck-studio-v0.4.2.zip`. Studio conserve ses trois onglets et étend Apparence aux widgets, icônes et réglettes avec aperçus et reset dédié, sans changer les palettes ni le schéma 1.
- Widgets : quatre formes, trois surfaces (Original/Contour/Sans bordure), opacité du fond 0–100 % sans affecter textes ou gestes. Audio, métriques simples, image, chat et groupe MPRIS. Monitoring/synthèses : option locale `monitorUseGlobalDesign` (false par défaut) ; le désactiver retrouve les paramètres individuels, seuils et couleurs de métrique intacts. Pas de refonte des composites historiques.
- Icônes : 75–125 %, teinte Original/Accent/Texte/Atténuée, traits fins/épais pour les SVG Twitch à contour. `EdgeCommandIcon` mutualise la teinte QtQuick.Effects déjà utilisée dans le projet ; ressources SVG originales et variantes claires/sombres. MPRIS adapte la taille/teinte du pictogramme hors pochette pour la couleur ; la croix du tiroir suit taille/teinte. Les avatars, emotes et pochettes ne sont pas recolorés.
- Réglettes : forme piste/poignée, piste Audio 4–12 px, teinte poignée ; barres de métriques simples suivent la forme. Hauteur de poignée, course, zones tactiles, mute et seuils inchangés. Qt natif non redessiné.
- Tiroir : `drawerTopFlare` (false par défaut), réglage dédié et aperçu. `DrawerFlare.qml` trace une coque à raccord supérieur concave et double liseré ; position ouverte y=0 (historique y=4 sinon). Évasement borné aux marges, contenu, geste, services, marques et fermeture inchangés. Le décor ne capture pas les gestes.
- Tests : `test_extended_appearance.js` couvre migration, 8 palettes, géométrie, ressources et tracé Canvas simulé. Voir `docs/VALIDATION.txt` pour exécution et limites. Pas de nouveau paquet ; rendu Qt/Wayland et tactile à valider sur le poste.

## 0.4.2 — Personnalisation des boutons

- Base exclusive : `edgedeck-studio-v0.4.1.zip`. Réglages globaux réorganisés : navigation et Overview à gauche, apparence et interface Studio à droite. Trois onglets fixes conservés. Nouveau `studio/AppearanceSettings.qml` avec quatre formes illustrées, trois styles, aperçu interactif isolé et retour au design d’origine sans modifier le thème.
- `globalSettings.buttonShape` (`original`, `square`, `rounded`, `pill`) et `buttonStyle` (`original`, `outline`, `filled`) : options facultatives validées dans `Layout.js`, sauvegarde via le store existant, schéma 1 conservé. Original conserve les variantes historiques. Rayon arrondi 12 px maximum, capsule limitée à la moitié du plus petit côté ; état sélectionné/pressé et focus préservés.
- Périmètre : boutons personnalisés Twitch Favoris (dont sélecteur), fermeture du tiroir, commandes MPRIS sans image ni mode sans cadre. Les boutons natifs Qt, pochettes, réglettes, coques, zones tactiles et réglages monitoring ne sont pas redessinés. Aucun nouveau lecteur, service, paquet ou scope. Tests de migration, formes, styles et raccordements dans `test_button_appearance.js` ; runtime Qt/Wayland et rendu à valider sur le poste. Industrialisation reportée.

## 0.4.1 — Design System commun (progressif)

- Base exclusive : `edgedeck-studio-v0.4.0.zip`, branche tiroir. Aucun redesign, nouveau widget, nouveau service ni changement du schéma 1 voulu. `design/Tokens.js` centralise les valeurs visuelles existantes et la résolution de couleurs historiques ; les huit palettes restent dans `core/Layout.js` sans modification.
- Surfaces, fonds de boutons et pistes/poignées de fader réutilisables dans `design/`. Les boutons Twitch et × du tiroir conservent leurs couleurs et états, les réglette Audio et barre de métrique leurs géométries. `SwipeLogic.faderLevel` accepte la hauteur de poignée en gardant la valeur par défaut historique et la logique de geste. Les décors n'ajoutent pas de gestionnaire d'entrée.
- Tokens appliqués à Twitch (barre, favoris, avatars, menus, chat, lecteur), Audio, tiroir/coque, widgets de métriques, monitoring, média, image et aux styles de Studio. Les rayons et couleurs personnalisés, variantes compactes, frameless et géométrie des tabs sont préservés. Certaines valeurs graphiques locales et les contrôles natifs restent en place ; pas de nouvel éditeur de tokens dans Studio.
- Nouvelle documentation locale `design/MODULE_CONTEXT.md`, `./scripts/test-module.sh design`, test `test_design_system.js` ; les assertions statiques historiques résolvent les tokens de production et conservent leurs attentes. Voir `docs/VALIDATION.txt` pour résultats. Aucun nouveau paquet. Validation réelle QML/Wayland et comparaison visuelle à effectuer ; industrialisation prévue en v0.4.2.

## 0.4.0 — Refactorisation modulaire progressive

- Base exclusive : `edgedeck-studio-v0.3.11.zip`. Aucun nouveau comportement ni redesign voulu ; schéma 1, IDs, catalogue, services, workers et réglages conservés. Le shell et les composants Audio/Tiroir/Monitoring/MPRIS restent en place. La branche Streaming abandonnée n'est pas réintroduite.
- Twitch Favoris : `pages/FavoritesPage.qml` conserve l'état, les actions, un seul MediaPlayer et les workers ; cinq vues indépendantes dans `modules/twitch/` (lecteur visuel, barre, réglages, favoris, chat) et trois contrôles réutilisés. Les références aux objets sont exposées par alias et les vues reçoivent explicitement le contrôleur. Dimensions, couleurs, z, gestes et gestion du chat conservés par extraction. `iconSource()` reste dans la façade pour résoudre les ressources historiques.
- Studio : `StudioWindow.qml` garde les tabs, viewport, palette, molette et dialogues. `StudioPages.qml` assemble les panneaux `StudioPageList`, `StudioCanvasCatalog` et `StudioWidgetProperties`. Extraction des entrées/contrôles géométriques et des quatre styles d'éditeur, sans modifier les valeurs. Contexte `win` et hauteur explicites ; signaux de dialogue remontés à la fenêtre. `contentHeight: availableHeight` et molette confirmée conservés.
- Documentation locale : `docs/ARCHITECTURE.md` et `MODULE_CONTEXT.md` pour huit périmètres. `scripts/test-module.sh` permet les tests ciblés ; `scripts/test.sh` reste obligatoire en livraison.
- Tous les tests historiques conservés ; les vérifications statiques lisent les fichiers réels à leurs nouveaux emplacements. Nouveau `test_module_architecture.js` : raccordements, alias, unicité des instances, commits de saisie simulés et imports relatifs. Voir `docs/VALIDATION.txt` pour résultats. Pas de nouveau paquet ; Qt/Quickshell/Wayland réels restent à valider avant de poursuivre les changements fonctionnels. Design System global et release/CI automatiques différés.

## 0.3.11 — Tiroir épuré et onglet dédié

- Base exclusive : `edgedeck-studio-v0.3.10.zip`. Suppression de « ACCÈS RAPIDE » et du titre « MIXEUR AUDIO » dans le tiroir uniquement. Cadre coque extérieur, poignée, trois marques et bouton × conservés ; suppression des contours internes décoratifs et des bordures de pistes. Mixeur sans fond extérieur ; flèches de pistes toujours disponibles si nécessaire, rangée masquée sans débordement.
- `WidgetHost.frameless` désactive le contour externe des widgets compatibles dans le tiroir (Audio, métriques, synthèses, images et MPRIS), sans modifier les widgets de page ou leurs options sauvegardées. Les commandes conservent leurs fonds et surfaces tactiles ; aucune modification des services, gestes, lecteurs ou chat.
- Studio : troisième onglet « Tiroir », sélection/désactivation via le même `globalSettings.overlayWidget` et aide aux gestes. Les réglages de bande/animation et la réinitialisation globale restent dans Réglages globaux. Géométrie des trois tabs adaptée au zoom, retour en haut à chaque changement d’onglet, aperçus de pages désactivés hors de leur onglet. Le correctif `contentHeight: availableHeight` et la correction syntaxique de 0.3.10 sont conservés.
- Nouveau `tests/test_drawer_clean.js` (97 assertions) ; tests de coque, réglages globaux, tiroir et géométrie des tabs adaptés à la nouvelle présentation, sans suppression des tests fonctionnels. Schéma 1, aucun nouveau paquet. Validation graphique et QML complet à effectuer sur le poste.

## 0.3.10 — Correctif de démarrage QML

- Base exclusive : `edgedeck-studio-v0.3.9.zip`. Le journal fourni par l’utilisateur signale `Unexpected token ';'` dans `core/WidgetDrawer.qml:68:96` : point-virgule après le groupe de propriétés `anchors { ... }`. Ce défaut est confirmé dans l’archive.
- Réécriture du groupe `anchors` de l’en-tête sur plusieurs lignes, sans changement de valeurs, d’habillage ou de gestes. Aucun autre fichier applicatif modifié.
- Nouveau test statique `tests/test_drawer_qml_syntax.js` reproduisant le motif invalide et vérifiant le groupe corrigé. Les tests Node ne valident pas la grammaire QML entière. Le lancement réel reste à vérifier sur le poste ; l’avertissement de compilation Quickshell/Qt 6.12.0/6.12.1 est indépendant et n’est pas corrigé par ce patch.

## 0.3.9 — Habillage coque du tiroir

- Base exclusive : `edgedeck-studio-v0.3.8-tiroir.zip` (pas la branche Streaming abandonnée). Contour extérieur arrondi à 18 px, double liseré sombre/clair de 3 + 1 px et décroché décoratif avec trois marques obliques dans l’en-tête. Les couleurs dérivent du thème actif ; le décor ne capture aucune entrée.
- Mixeur Audio dans le tiroir : cadre à rayon 14 px, cartes de pistes à rayon 9 px, réglette plus arrondie, contours des boutons de navigation/mute et bouton de fermeture assortis avec état pressé. `coqueStyle` est désactivé par défaut dans `WidgetHost` et `AudioMixer`, activé seulement par le tiroir. Les widgets de page et la barre Twitch conservent leur aspect.
- Aucun changement des dimensions du tiroir, des gestes, des volumes, des services, de la configuration ou du schéma 1. Nouveau `components/CoqueRim.qml` décoratif ; test statique `tests/test_drawer_coque.js`. Rendu réel Qt/Wayland à valider.

## 0.3.8 — Tiroir global de widgets (base 0.3.7)

- La version Streaming 0.3.8 a été abandonnée à la demande de l’utilisateur. Cette livraison est nommée `0.3.8-tiroir` pour la distinguer ; `VERSION` reste 0.3.8. Aucun code de cette branche Streaming n’est repris.
- Glissement vertical depuis le bord haut : panneau superposé à toutes les pages, suit le doigt, seuil 64 px logiques (20 % de 320 px), animation 220 ms réglable. Fermeture par glissement vers le haut de l’en-tête, ×, toucher extérieur ou Échap. Le petit trait central permet aussi l’ouverture au tap. Le swipe horizontal reste délégué à la navigation sur la bande activée ; aucune navigation déclenchée par le mixeur. L’Overview ferme le tiroir, dont la visibilité est temporaire. Pas de changement de page, de redimensionnement de vidéo ni de redémarrage du lecteur.
- Mixeur Audio global disponible sans créer de widget de page, mêmes nœuds PipeWire partagés. Réglages globaux : désactivation ou choix d’un widget compatible déjà présent avec reprise de ses rôles (dont filtres audio). Le widget de page reste intact ; fallback Audio global si supprimé. Exclusion des composites système, lecteurs vidéo et chats, pour ne pas dupliquer ces composants. Bande supérieure au minimum 18 px si actif ; swipe horizontal désactivé dans cette bande si réglage historique à zéro. Un widget dans le tiroir, schéma 1, aucun nouveau paquet.
- `core/Drawer.js`, `DrawerGesture.qml`, `WidgetDrawer.qml`, `shell.qml`, store et réglages Studio ; tests `test_widget_drawer.js`, contrat global et garde Overview adaptés. Validation tactile/Wayland sur le poste nécessaire.

## 0.3.7 — Barre unifiée Pro flottante

- Widget Twitch Favoris : une seule barre superposée à la vidéo (472 × 48 px logiques, boutons 40 × 40, icônes SVG 20 px, fond thématique à 90 %, animation d’opacité 180 ms). Sélecteur et menu compact conservés, point vert uniquement pour un direct confirmé. Lecture/arrêt, son, zoom, immersion, chat et menu « … ». Les réglages de qualité, volume, mode allégé, ajout/retrait, lien Web et état des favoris restent accessibles dans ce menu secondaire.
- Chat affiché : barre permanente sur page active (hors Overview). Chat masqué : barre visible temporairement, disparition après 3 s sans interaction ; appui simple sur la vidéo pour afficher/masquer, même pendant le chargement ou à l’arrêt. Menus ouverts, pression, pan, pincement et navigation dédiée suspendent le délai ; fermeture des menus lors d’un changement de page, de chat, de mode immersion ou de l’Overview. Une surface ↔ Pages en bas à gauche reste accessible, réduite visuellement à un trait quand la barre est cachée. Le chat seul ne réserve plus l’ancien bloc de commandes ; la barre n’impose aucune marge au lecteur et évite la bande de swipe globale. Si le split est très étroit, la barre peut déborder sur le chat, dont l’en-tête est alors décalé.
- `pages/FavoritesPage.qml`, `core/VideoPanGesture.qml`, `shell.qml` (exposition de la hauteur de la bande existante), 10 ressources SVG (cinq icônes en deux variantes). Le signal `tapped` est émis par le gestionnaire à un doigt uniquement si le geste suivi n’a pas acquis d’axe, n’est pas pincé/annulé et n’est pas un appui long ; pas de nouvelle surface concurrente sur la vidéo. Tests anciens maintenus (trois assertions de câblage/harnais adaptées au déplacement des contrôles), nouvelle suite `test_favorites_toolbar.js`. Pas de nouvelle dépendance, de changement API, de lecteur ou de configuration. Validation Qt/Wayland sur le poste nécessaire.

## 0.3.6 — Favoris triés et panneau chat escamotable

- Tri d’affichage stable : chaînes en direct, statut inconnu, chaînes hors ligne grisées en dernier. Ordre enregistré conservé dans chaque groupe ; si les statuts sont globalement invalidés, ordre initial sans grisé trompeur. Aucun changement de favori sélectionné, de fichier de favoris, de cadence Helix ni d’action de sélection. Le modèle de liste n’est remplacé que si son ordre ou son contenu change.
- Bouton « Masquer le chat » dans les contrôles et en immersion : panneau latéral et séparateur invisibles et non interactifs, vidéo sur toute la largeur. Bouton « Afficher le chat » en bas à droite et sortie d’immersion disponible ; surface de swipe « ↔ Pages » même sans bande globale. Ratio du split préservé ; zoom/pan recalculés, geste en cours annulé sans redémarrage du lecteur. Chat et historique gardés en mémoire et alimentés ; état de visibilité temporaire (visible au lancement).
- Seul `pages/FavoritesPage.qml` change côté application. Nouveau test `tests/test_favorites_view.js` : ordre stable, invalidation, identité de sélection, géométrie du split et du zoom, bascule de visibilité et raccordements. Aucune nouvelle dépendance, aucun changement de backend ni de schéma ; rendu et interaction réels à vérifier sur le poste.

## 0.3.5 — Pincement vidéo Twitch

- Deux doigts sur la vidéo : écarter pour zoomer, rapprocher pour dézoomer jusqu’à l’image entière. Facteur continu 1×–4× de l’image ajustée, avec borne haute au moins égale au cadrage de remplissage historique pour les ratios extrêmes. Zoom autour du centre des doigts dans les limites de recadrage ; aucune rotation. Les bandes naturelles du mode ajusté sont permises, sans bande supplémentaire créée par le pan.
- Les boutons Zoom vidéo / Image entière gardent leur fonction de cadrage et reflètent le zoom manuel. Glissement à un doigt conservé, limité aux axes recadrés ; si les deux débordent, le geste verrouille l’axe dominant. Annulation du swipe en cours à la prise du pincement ; priorité prévue pour l’Overview trois doigts. Le chat, le split, le volume, le flux et le backend sont inchangés.
- Facteur temporaire, non persisté ; retour au cadrage courant centré au changement de chaîne ou à la perte de disponibilité du flux, remise à zéro via le bouton. Tests de géométrie, fonctions QML simulées et raccordements ajoutés ; seule l’assertion statique du changement de mode du test antérieur est adaptée au garde de pincement. Validation tactile réelle encore nécessaire.

## 0.3.4 — Glissement de la vidéo en mode zoom

- Lecteur Twitch Favoris : déplacement au doigt ou à la souris uniquement sur l’axe où l’image recadrée déborde (vertical si la largeur tient, horizontal si la hauteur tient). Aucun déplacement si les proportions correspondent ou si les dimensions sont inconnues. Limites recalculées selon le format vidéo et le split ; pas de bande vide créée par le déplacement.
- Axe dominant verrouillé à partir du seuil existant de 6 px canvas ; déplacement en unités locales, inversion immédiate aux limites. En cas de débordement horizontal, priorité au déplacement vidéo, sans basculer vers le swipe à la limite ; sinon swipe horizontal habituel. La bande supérieure (si activée), le chat, les autres surfaces et le geste trois doigts restent disponibles.
- Recentrage en changeant de chaîne, en basculant le zoom ou lorsque la vidéo n’est plus disponible ; les offsets sont bornés lors d’un redimensionnement. Aucun changement de lecteur, backend, layout ou données persistantes. Tests de géométrie et de gestes simulés ajoutés ; validation tactile réelle à effectuer.

## 0.3.3 — Menu des favoris Twitch compact

- Lignes du menu réduites de 52 à 36 px logiques, avatars de 40 à 24 px, noms de 20 à 16 px, espacement horizontal de 10 à 6 px et coche de 18 à 15 px.
- Sélecteur de la chaîne courante inchangé (40/30/18 px) ; chaque ligne reste sélectionnable sur toute sa largeur. Grisé, ordre, surbrillance, défilement et backend inchangés.
- Nouveau test statique des dimensions comparées et des raccordements ; échec reproduit avant modification. Aucun nouveau paquet ni changement de schéma. Rendu tactile réel à valider.

## 0.3.2 — Correction du grisé des favoris Twitch

- Retour utilisateur : le grisé ne s’affiche pas sur le ZIP v0.3.1. Défaut reproduit par test : un curseur Helix sur une réponse filtrée mixte faisait perdre tous les statuts. Le filtre `user_login` garantit tous les directs correspondants ; le curseur seul n’invalide plus la réponse. Cause sur le poste non confirmée sans diagnostic réel.
- Contraste renforcé pour les favoris hors ligne : avatars désaturés à 50 % d’opacité, noms atténués à 65 %. Sélection et coche préservées.
- Diagnostic terminal `[EdgeDeck favorites]` : nombres live/offline/unknown et code HTTP ou type d’erreur, sans secret. Les erreurs réelles laissent les statuts inconnus, sans grisé trompeur.
- Trois tests Python supplémentaires, cinq assertions JS supplémentaires ; aucun changement de dépendance ni de schéma. Rendu réel à valider.

## 0.3.1 — Favoris Twitch hors ligne

- Noms atténués selon le thème et avatars désaturés pour les favoris signalés hors ligne par Helix, dans le menu et le sélecteur fermé. Ordre, coche de sélection et actions inchangés.
- Requête groupée `GET /helix/streams` (100 favoris maximum) avec le jeton applicatif déjà utilisé pour les profils ; rafraîchissement toutes les 60 s sur page active, et selon temporisation à l'ouverture du menu. Échec réseau, réponse invalide ou profil inconnu : pas de grisé par défaut.
- Aucune migration, aucun nouveau paquet ni scope OAuth ; lecteur, chat, gestes et réglages préservés.
- Six tests Python et une suite JavaScript ajoutés ; validation graphique à effectuer sur le poste. Voir `docs/VALIDATION.txt` et `docs/QA.md`.

## 0.3.0 — Consolidation & Documentation

- Base de référence : archive complète 0.2.19. Aucun changement de fonctionnalité ni de schéma ; sources et tests préexistants conservés à l'identique.
- Nouveau `PROJECT_CONTEXT.md`, `AGENTS.md`, `CHANGELOG.md`, `VERSION`, `.gitignore`, README unifié, `docs/QA.md` et rapport de validation.
- Lanceur de tests centralisé `scripts/test.sh` ; contrôle syntaxique shell, AST Python, JSON et SVG.
- Anciennes notes et README déplacés dans `docs/history/v0.2/` pour éviter les procédures contradictoires. Caches Python exclus ; aucun module applicatif supprimé sans preuve d'inutilité.
- Préservation des correctifs utilisateur (molette et géométrie des tabs). Validation graphique non effectuée dans le conteneur.

## Branche 0.2 — Studio

| Version | Évolution |
|---|---|
| 0.2.19 | Reprise du direct du chat, compteur d'insertions après pause, bouton accentué ; historique plafonné à 100 lignes. |
| 0.2.18 | Proportions natives des emotes et réduction proportionnelle selon largeur. |
| 0.2.17 | Liens HTTP/HTTPS/www, copie partielle ou entière par panneau de message ; correctif utilisateur `contentHeight: availableHeight` intégré. |
| 0.2.16 | Géométrie explicite des tabs via Qt Quick Templates, marge haute, arrondis supérieurs ; texte coupé corrigé ensuite manuellement par l'utilisateur. |
| 0.2.15 | Tabs compacts, marges et coins arrondis. |
| 0.2.14 | Remplacement du WheelHandler par une MouseArea, diagnostic des modificateurs ; fonctionnement confirmé par l'utilisateur. |
| 0.2.13 | Raccourci configurable modificateur + molette, persistance du choix. Première implémentation défaillante sur le poste. |
| 0.2.12 | Les libellés, dimensions et trait des tabs suivent le zoom. |
| 0.2.11 | Tabs en haut de Studio au lieu de boutons. |
| 0.2.10 | Réglages globaux, seuil configurable, boucle, animation, Overview, indicateurs, thème et zoom. |
| 0.2.9 | Overview trois doigts, sélection et réorganisation des pages/widgets, fallback tray/bouton/IPC. |
| 0.2.8 | Emotes officielles et badges via EventSub/Helix, composant chat partagé. |
| 0.2.7 | Cinq widgets MPRIS, pochette, contrôle du lecteur, choix commun. |
| 0.2.6 | Preset Monitoring neuf widgets, aperçu réel des styles et simulation isolée. |
| 0.2.5 | Collecteur de monitoring central, 94 métriques, styles configurables et catalogue filtré. |
| 0.2.4 | Gestes directionnels des trois chats, suivi du bas, saisie numérique validée au clavier. |
| 0.2.3 | Zoom Studio 75–200 %, arbitrage swipe horizontal/volume vertical. |
| 0.2.2 | Profils de latence Qt Multimedia, traces des étapes de démarrage. |
| 0.2.1 | Swipe suivant le doigt, seuil 25 % historique, streaming en arrière-plan. |
| 0.2.0 | Studio modulaire, grille, pages vierges, thèmes, widgets, mixeur PipeWire, édition depuis autre écran et tray ; correctif syntaxe QML initial. |

## Branche 0.1 — historique antérieur

Résumé issu des échanges de développement, non réaudité intégralement pour cette livraison : première interface de monitoring/Twitch/vidéo ; passage de QtWebEngine à Qt Multimedia + Streamlink (0.1.4) ; modes d'affichage vidéo, split redimensionnable, avatars, dropdown intégré, lecture automatique, SVG et volume mémorisé (0.1.4.1 à 0.1.4.6). La branche 0.2 reprend ces principes dans une architecture modulaire. Ne pas utiliser les anciens ZIP 0.1 comme base de nouvelles modifications.

- Reprise alpha.1 : migration locale des favoris vers un modèle versionné, projection historique conservée ; validation hors interface PASS.

- Alpha.1 (préparation) : persistance opportuniste des identités Twitch via Helix existant ; tests ciblés PASS.


## 2026-12-16 — Cadrage documentaire modularisation
- Architecture cible et plan de lots ajoutés ; règles de reprise progressive et index actualisés. Aucun changement applicatif, VERSION ou qualification.

- Lot 0 : clôture documentaire après vérification du diff, des liens et de la suite hors interface ; qualification applicative inchangée.

- Lot 1 (en cours) : baseline et correction du harnais QA pour une cible `qmltestrunner` absente via `qtchooser` ; régression simulée, suite hors interface PASS, gate partiel 77. Aucun changement applicatif.

- Lot 1 : après retour Qt 6.12.1, correction ciblée de l’index activé dans les préférences Favoris Studio et garde de destruction des clients ; régressions renforcées, revalidation Qt en attente.

- Lot 1 : revalidation utilisateur rapportée (75 PASS, 0 FAIL, 2 SKIP Qt ; INI et lint PASS) ; gate partiel 77, qualification réelle toujours ouverte.

- Lot 1 : diagnostic de compatibilité interbranche Waveform et procédure de recette sur copie ; démarrage retrouvé rapporté, aucun changement de code ni qualification nouvelle.

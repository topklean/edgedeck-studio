# Instructions de développement

## Règles générales

- Répondre en français.
- Être concis et précis.
- Respecter l'architecture existante.
- Ne pas inventer de fonctionnalités.
- Ne pas ajouter de dépendances sans validation.
- Signaler les informations manquantes.

## Développement

- Analyser les fichiers concernés avant modification.
- Modifier uniquement ce qui est nécessaire.
- Privilégier les modifications ciblées.
- Ne pas régénérer les fichiers inchangés.
- Réutiliser les composants existants.
- Éviter la surarchitecture.

## Économie de tokens

- Ne pas répéter le contexte connu.
- Ne pas afficher le code inchangé.
- Limiter les explications au strict nécessaire.
- Utiliser des diffs lorsque cela est possible.
- Ne pas analyser l'intégralité du projet sans nécessité.

## Validation

- Identifier les impacts et les risques.
- Ajouter ou adapter les tests nécessaires.
- Ne jamais prétendre qu'un test a réussi sans l'avoir exécuté.
- Signaler les décisions techniques non validées.

## Fin de tâche

- Résumer les modifications.
- Indiquer les fichiers concernés.
- Indiquer les tests effectués.
- Mettre à jour la documentation pertinente.

# AGENTS.md — Règles de développement EdgeDeck Studio

Depuis v0.6.2.1, le mode indépendant est la valeur initiale. Le suivi du dashboard se commande explicitement. Les composants de Studio lisent leur contexte de fenêtre via StudioPalette.forItem ou le contrôleur injecté. Ne jamais modifier les objets du catalogue. Les aperçus reçoivent store.theme. Vérifier les réglages indépendants et synchronisés, la restauration, les contrôles détachés et les deux rôles de la boîte de suppression. Voir [Studio](../../../studio/MODULE_CONTEXT.md).

Depuis v0.6.2, conserver Layout.js comme façade. Les tests Node chargent ses imports Qt via tests/helpers/layout.js. Pour toute suppression ordinaire, passer par DeletionDialog et vérifier la cible au moment de la décision. Aucun raccourci Delete global. Garder les confirmations de sécurité indépendantes. Voir [core](../../../core/MODULE_CONTEXT.md).

Depuis la v0.6.1, lire [core](../../../core/MODULE_CONTEXT.md) avant de toucher aux besoins et collecteurs. Maintenir une seule paire de processus hors fenêtres, une supervision commune sans chat et les alias du shell. Lancer `./scripts/test-module.sh core` puis la suite complète.

Depuis v0.6.0 : les workers restent des points d’entrée, pas des bibliothèques de services. Importer le transport et la configuration Twitch depuis `backend/twitch_transport.py`, l’autorité des jetons utilisateur depuis `backend/chat_auth.py` et l’émetteur JSON-lines depuis `backend/backend_protocol.py`. Ne pas réintroduire d’import de `collector.py` dans le chat/profils ni de `chat.py` dans le compte/envoi. Garder les signatures CLI, les messages, délais et politiques de reprise, ainsi que l’ordre et les chemins des verrous existants. Tester les frontières hors réseau ; aucun jeton réel. Un domaine de refactoring par lot, sans renommer les IDs ni déplacer simultanément shell, store et contrôleurs. Lire [contexte backend](../../../backend/MODULE_CONTEXT.md) et [contrat](../../contracts/backend-protocol.md).
Depuis v0.5.17.6 : conserver les sept styles historiques et le huitième `soft-b` opt-in ; aucun contour noir imposé, palette du thème et géométrie des gestes conservées. Vumètres : lire `PwNodePeakMonitor.channels` et `peaks` de la capture, jamais `peak` dupliqué. FL/FR indépendant par identité, MONO explicite, AUX et cartes inconnues sans capture ; mesure invalide indisponible. Un seul moniteur par delegate actif, jamais de capture dans les aperçus Studio. Conserver les protections de cycle de vie, les 48 px de fader et la largeur minimale 70 px. Tester un signal gauche seul puis droit seul sur le poste, sans modifier le graphe.

Depuis v0.5.17.5 : pour les listes de pistes dans Studio, utiliser `StudioTrackCheckBox` et les tokens logiques de taille (44 px minimum, indicateur 24 px, texte 15 px), sans appliquer une seconde fois le zoom du canvas. Garder la sémantique native CheckBox et les clés du store. Les tests de popup doivent vérifier la largeur attendue bornée par la fenêtre effective, attendre le placement puis tester le clic réel ; ne jamais supprimer une assertion pour masquer un défaut.


Depuis v0.5.17.4 : les popups du menu audio Studio vivent hors du canvas zoomé ; appliquer l’échelle une seule fois à leurs dimensions et vérifier le clic réel à 75/100/125/150/200 %. La taille des options est un token logique, la palette Studio reste dédiée. Le clavier conserve la géométrie stable, l’alpha n’affecte que les fonds, l’indicateur de page est masqué seulement pendant la visibilité du clavier actif. Pour l’effacement tactile, utiliser les bornes UTF-16 explicites du helper `ChatDraft.js` et tester les emojis, sélections et curseurs sans introduire de caractère de remplacement ; ne pas intercepter le clavier physique ni modifier le protocole d’envoi. Ne pas considérer les tests Node comme une preuve du moteur Qt.


Depuis v0.5.17.3 : pour le clavier, calculer la géométrie depuis la surface disponible ; ne pas faire dépendre la largeur implicite de la largeur allouée via la police. Préserver les emplacements lors du changement de mode ; tester les clics immédiatement après la bascule et installer la surveillance des warnings avant la création du composant testé.

Les demandes de l'utilisateur et les sources de la version cumulative courante font foi. Lire `VERSION`, `PROJECT_CONTEXT.md`, `README.md`, `CHANGELOG.md`, puis `docs/ARCHITECTURE.md` et les contextes concernés. `docs/ROADMAP.md` et les contrats marqués **proposition** ne constituent pas une autorisation d'implémenter anticipativement des fonctionnalités. Les archives documentaires ne sont pas normatives.

## Invariants spécifiques en vigueur

Depuis v0.5.0 : la fenêtre Studio Minimal possède une palette dédiée, indépendante par défaut et synchronisable depuis v0.6.2.1. Toute modification de son habillage reste dans `studio/`. Les aperçus effectifs gardent `store.theme` ; les nouvelles maquettes audio sont passives, ne créent ni moniteur PipeWire ni lecteur et ne commandent pas le volume. Garder les huit catégories, les quatre onglets fixes (Pages et widgets, Réglages globaux, Tiroir, Comptes), les ScrollView locaux et les séparateurs redimensionnables. Ne pas réintroduire une hauteur globale forcée pour accueillir une liste de paramètres.

Depuis v0.4.3 : les réglages graphiques facultatifs utilisent le store existant ; Original et raccord supérieur désactivé préservent les défauts. L’héritage monitoring est opt-in et ne réécrit pas les paramètres locaux. Les SVG à contour dérivés conservent la géométrie des originaux ; `DrawerFlare` et `EdgeCommandIcon` restent décoratifs. Tester `test_extended_appearance.js` et les gestes réels sans confondre simulation Canvas et rendu Qt.

Ces consignes s'appliquent à toute intervention dans ce dépôt. Le projet est un dashboard Linux personnel, pas un service distant. Les demandes de l'utilisateur et les sources de la version courante font foi. Ce fichier documente des règles de travail, pas des permissions d'accès au poste.

Depuis v0.5.9 : conserver le service TwitchAccount unique et les verrous compte/chat/refresh ; ne jamais exposer les jetons ni les secrets au QML. YouTube et OBS restent des emplacements futurs, aucun worker associé.

Depuis v0.5.15 : utiliser exclusivement les sorties audio existantes. Aucun null sink, aucune administration de bus, aucun changement de graphe PipeWire/QPWGraph. Le routage intégré est indexé par wid ; ne pas assimiler l’identité logique au nom du flux natif.

Depuis v0.5.16 : chaque illustration d’architecture produite dans les échanges doit être intégrée au dépôt au prochain lot, sous `docs/images/architecture/` (SVG/PNG/JPG ou autre format lisible, source éditable si possible). Insérer les références Markdown relatives au bon endroit et actualiser la [galerie](../../images/architecture/README.md). Séparer les schémas implémentés, observés, proposés et abandonnés ; jamais de capture privée utilisateur sans demande. Vérifier les liens et le rendu des illustrations. Les routes audio persistantes sont propriété du DashboardStore, sans deuxième fichier de configuration ; ne pas assimiler une sélection Qt à une preuve du graphe.

Depuis v0.5.17 : reproduire les illustrations générées dans le chat avec la même géométrie, les mêmes couleurs et libellés, idéalement exporter le SVG autonome d’origine en développant les expressions ; PNG/JPG acceptable si le rendu est disponible. Ne pas substituer une autre mise en page Graphviz. Signaler toute différence ou approximation (notamment composants interactifs, thème/polices), ne jamais prétendre à une capture pixel à pixel si indisponible. Les anciens DOT restent historiques. Les commandes logiques des lecteurs utilisent les AudioOutput existants, sans piste PipeWire artificielle, attribution native devinée ni mesure simulée. Ne jamais modifier les routes d’un autre wid.

Depuis v0.5.17.1 : illustrations documentaires sur fond noir opaque #0d0d0d, texte clair et contrasté, géométrie du chat conservée. Ne pas modifier les thèmes de l’application pour cette préférence documentaire. Les composants QML non visuels utilisant les signaux attachés Component doivent importer QtQml (ou QtQuick si nécessaire) explicitement. Les tests statiques ne remplacent pas le chargement de ces composants.

Depuis v0.5.17.2 : configuration audio exclusivement dans l’inspecteur Studio, pas de bouton/popup Lecteurs dans le mixeur ou le tiroir. Ne pas supprimer le registre interne par wid ni les commandes du lecteur. Toute nouvelle surface interactive doit réutiliser les composants et tokens du Design System (ou StudioPalette pour Studio) : pas de contrôles Qt génériques non habillés, focus lisible, taille tactile, état désactivé et contraste. Chat Twitch Favoris : champ en pied de chat, clavier non modal au bas de la vidéo sur sa largeur ; alpha sur le fond uniquement, aucun lecteur/worker supplémentaire, aucun envoi automatique ni réutilisation d’un brouillon d’un autre compte/canal. Vérifier les gestes hors clavier et le focus, le clavier physique, les huit thèmes, la recette réelle et les illustrations sombres.

## Avant toute modification

1. Lire `VERSION`, `PROJECT_CONTEXT.md`, `CHANGELOG.md` et `README.md`. Identifier les fichiers réellement concernés. Vérifier la version de l'archive, ne jamais repartir d'un ancien ZIP ni reconstruire le code à partir d'une maquette de conversation.
2. Si l'utilisateur a appliqué un correctif manuel depuis la dernière archive, obtenir ou intégrer le diff réel avant de modifier la même zone. Le correctif d'onglets `contentHeight: availableHeight` est déjà intégré. Ne pas supposer que le fichier local du poste correspond exactement au ZIP.
3. Vérifier les contrats et la compatibilité des API Qt/Quickshell/Twitch dans leurs documentations officielles lorsqu'une modification en dépend. Les références historiques ne prouvent pas la disponibilité actuelle.
4. Effectuer un changement ciblé et réversible. Ne pas renommer les IDs, changer les defaults ou refaire l'architecture sans nécessité et accord. Ne pas supprimer un fichier avant recherche des imports, usages dynamiques, tests, scripts et références.

## Travail par module depuis 0.4.0

- Après les documents racine, consulter `docs/ARCHITECTURE.md` et le `MODULE_CONTEXT.md` du périmètre. Lire uniquement les composants concernés et les interfaces partagées nécessaires ; ne pas reconstituer des sources depuis le chat. Les modules à documentation seule conservent leur implémentation aux emplacements historiques.
- Conserver les façades `pages/FavoritesPage.qml` et `studio/StudioWindow.qml`, le store et les services uniques ; pas d'IDs externes implicites, transmettre les contextes explicitement. Les alias du contrôleur Twitch doivent référencer les mêmes objets, jamais des copies ou de nouveaux lecteurs. Le chemin des SVG Twitch reste relatif à `pages/`. Pas de refonte globale des styles dans un changement ciblé.
- Pendant une itération, `./scripts/test-module.sh <module>` sélectionne les tests pertinents ; `./scripts/test.sh` reste obligatoire avant/après une livraison. Actualiser le contexte local et la carte des modules quand les interfaces changent. Les assertions statiques suivent les fichiers réellement montés et ne remplacent pas le chargement QML.

## Design System depuis 0.4.1

- Pour une modification graphique, lire `design/MODULE_CONTEXT.md` et `design/Tokens.js`, puis le contexte du module concerné. Réutiliser les surfaces, fonds de boutons et réglettes visuels lorsqu'ils correspondent au besoin. Les couleurs des huit thèmes restent dans `core/Layout.js` et les surcharges historiques passent par `Tokens.shade`.
- Les valeurs sont des pixels logiques, les variantes compactes restent distinctes, `frameless` et les personnalisations monitoring priment ; ne pas déplacer focus, gestes ou actions dans un décor. Ne pas modifier le schéma ni introduire un éditeur de tokens sans accord. Tester `./scripts/test-module.sh design` et les modules concernés ; garder les assertions sur les valeurs de référence et la suite complète.

## Règles techniques non négociables

- Conserver `schemaVersion:1` pour tout changement compatible ; si migration nécessaire, prévoir validation, sauvegarde et retour arrière explicites, tests avec anciens layouts et valeurs manquantes. Les pages existantes ne doivent pas être remplacées par un preset. Les données utilisateur restent hors de l'arbre source.
- Garder le runtime natif Quickshell/QML, les services MPRIS/PipeWire, Qt Multimedia et les workers Python. Pas de QtWebEngine ni de dépendance supplémentaire sans justification. Ne pas lancer deux lecteurs pour les miniatures/animations, ni arrêter Twitch au changement de page. Respecter les identifiants de modèles, l'Overview et le wrap circulaire.
- Préserver le swipe suivant le doigt, le seuil personnalisable, les axes dominants, le scroll vertical chat, le volume, la sélection/copier, le split vidéo/chat et le geste trois doigts. Tester le swipe depuis chaque zone interactive ; éviter qu'un geste déclenche un tap ou change un volume par erreur.
- Studio : tabs ancrés en haut, rayon supérieur léger, labels zoomés ; garder `contentHeight: availableHeight` et la `MouseArea.onWheel` validée par l'utilisateur. Molette sans modificateur = scroll. Ne pas revenir au `WheelHandler` défaillant sans preuve d'un correctif. Saisie numérique au clavier, commit Entrée/Tab, annulation Échap, pas de réinitialisation de la valeur au milieu de l'édition.
- Chat : mutualiser dans `core/ChatGesture.qml`, `ChatMessageContent.qml`, `ChatIcons.js` ; vérifier les trois intégrations. Ne pas forcer les emotes dans un carré ; conserver le texte de secours et la sécurité des liens. Compter les insertions, non les variations nettes de taille (100 messages max). Le bouton reprise du direct ne doit pas repositionner le chat avant le clic.
- Monitoring : une collecte partagée, pas de polling par widget ; valeurs absentes explicites ; ne pas inventer des données en production. Référencer une nouvelle métrique dans les deux registres et tester les options, valeurs absentes, unités et migrations. Sondes externes uniquement opt-in ; opérations SMART en lecture seule sans sudo.
- Sécurité : aucune collecte de secrets ; ne pas livrer de jetons, configs utilisateur, fichiers `.env`, URLs HLS signées ou logs privés. Ne pas lancer EdgeDeck en root, modifier Niri/Noctalia, installer des paquets, changer des permissions système ou réautoriser Twitch sans demande explicite. Aucun appel de commande shell construit à partir d'une chaîne non validée.

## Validation obligatoire

- Exécuter `./scripts/test.sh` avant/après le changement lorsque possible. Ajouter au moins un test de régression de la logique modifiée ; conserver les autres tests. Vérifier les erreurs et ne pas les masquer par des tests supprimés ou trop permissifs.
- Si un environnement Qt/Quickshell adapté est disponible, utiliser qmllint et effectuer un vrai chargement QML, puis la recette ciblée de `docs/QA.md`. Les tests Node simulant un QML ne prouvent pas sa syntaxe, son rendu ou les interactions Wayland.
- Pour les gestes/lecteurs, ne déclarer la fonctionnalité confirmée qu'après un test réel ou retour de l'utilisateur. Distinguer vérifié dans les sources, testé avec données simulées, testé en runtime et confirmé sur le poste. Les chiffres de tests doivent venir de la dernière exécution, pas des précédentes réponses.

Avant tout refactoring QML, utiliser le gate `./scripts/test-release.sh` sur un environnement compatible : 0 = contrôles automatisés réussis, 1 = échec, 77 = au moins un contrôle indisponible (jamais assimilé à un succès). Node.js et Sway ne sont pas requis pour le fonctionnement ni imposés sur le poste utilisateur ; un SKIP doit rester explicite, et ne bloque pas les autres étapes. Une recette Niri manuelle peut documenter le démarrage réel sans déclarer le smoke headless PASS. Ne pas masquer les avertissements qmllint ni substituer des mocks au runtime. Consulter [la procédure](../../qa/QML_VALIDATION.md) ; la recette sur le poste reste distincte.

## Livraison

- Incrémenter `VERSION`, mettre à jour le README, le changelog, le contexte et les limites impactées ; conserver les notes historiques. Rédiger les instructions en français, indiquer les fichiers modifiés et les dépendances nouvelles ou absentes.
- Fournir une archive complète cumulative avec dossier racine versionné et, si utile, un correctif minimal indiquant la version de départ. Ne pas inclure de fichiers utilisateur ni de caches. Laisser l'ancienne installation disponible et préciser comment revenir en arrière.
- Vérifier l'intégrité de l'archive, les fichiers attendus, les ressources et les exécutables. Utiliser un nom de fichier exact et un lien vérifié. Donner les vrais résultats des tests et mentionner les vérifications impossibles ; ne pas présenter une maquette comme un screenshot de l'application.
- Toute évolution des choix utilisateur validée sur son poste doit être intégrée aux sources suivantes et notée dans `PROJECT_CONTEXT.md`. À la fin d'une série de changements, actualiser la passation plutôt que dépendre de l'historique de chat.

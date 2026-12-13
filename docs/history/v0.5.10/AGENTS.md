# AGENTS.md — Règles de développement EdgeDeck Studio

Depuis v0.5.0 : la fenêtre Studio Minimal possède une palette dédiée, indépendante des thèmes du dashboard. Toute modification de son habillage reste dans `studio/`. Les aperçus effectifs gardent `store.theme` ; les nouvelles maquettes audio sont passives, ne créent ni moniteur PipeWire ni lecteur et ne commandent pas le volume. Garder les huit catégories, les quatre onglets fixes (Pages et widgets, Réglages globaux, Tiroir, Comptes), les ScrollView locaux et les séparateurs redimensionnables. Ne pas réintroduire une hauteur globale forcée pour accueillir une liste de paramètres.

Depuis v0.4.3 : les réglages graphiques facultatifs utilisent le store existant ; Original et raccord supérieur désactivé préservent les défauts. L’héritage monitoring est opt-in et ne réécrit pas les paramètres locaux. Les SVG à contour dérivés conservent la géométrie des originaux ; `DrawerFlare` et `EdgeCommandIcon` restent décoratifs. Tester `test_extended_appearance.js` et les gestes réels sans confondre simulation Canvas et rendu Qt.

Ces consignes s'appliquent à toute intervention dans ce dépôt. Le projet est un dashboard Linux personnel, pas un service distant. Les demandes de l'utilisateur et les sources de la version courante font foi. Ce fichier documente des règles de travail, pas des permissions d'accès au poste.

Depuis v0.5.9 : conserver le service TwitchAccount unique et les verrous compte/chat/refresh ; ne jamais exposer les jetons ni les secrets au QML. YouTube et OBS restent des emplacements futurs, aucun worker associé.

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

## Livraison

- Incrémenter `VERSION`, mettre à jour le README, le changelog, le contexte et les limites impactées ; conserver les notes historiques. Rédiger les instructions en français, indiquer les fichiers modifiés et les dépendances nouvelles ou absentes.
- Fournir une archive complète cumulative avec dossier racine versionné et, si utile, un correctif minimal indiquant la version de départ. Ne pas inclure de fichiers utilisateur ni de caches. Laisser l'ancienne installation disponible et préciser comment revenir en arrière.
- Vérifier l'intégrité de l'archive, les fichiers attendus, les ressources et les exécutables. Utiliser un nom de fichier exact et un lien vérifié. Donner les vrais résultats des tests et mentionner les vérifications impossibles ; ne pas présenter une maquette comme un screenshot de l'application.
- Toute évolution des choix utilisateur validée sur son poste doit être intégrée aux sources suivantes et notée dans `PROJECT_CONTEXT.md`. À la fin d'une série de changements, actualiser la passation plutôt que dépendre de l'historique de chat.

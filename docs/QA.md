# Recette — référence v0.6.9

Recette fonctionnelle R01–R10 acceptée globalement le 16 décembre 2026 ; lot 1 clos sur validations cumulées et dérogation QA limitée (gate 77, smoke non exécuté). Les scénarios ci-dessous restent les références de non-régression, pas des PASS individuels. Voir [DEV_STATE](../DEV_STATE.md).

Pour les lots de modularisation, les [critères M01–M06](contracts/modular-boundaries.md#validation) complètent ces scénarios sans les remplacer. Le lot 2 est documentaire : aucune nouvelle recette runtime/0.7.0 ni dérogation.

## Lot 16 — migration ciblée des préférences Twitch

Lot clos sur validation globale et accord du mainteneur après communication du gate 77 et de ses SKIP ; aucun détail de recette ni nouveau PASS natif déduit. Les critères ci-dessous restent les références de non-régression, sans reconduction de réserve pour le lot suivant.

Migration de code pur uniquement, sans changement visible ni migration de données. Le Core conserve `Layout.favoritePreferences`, `LayoutOptions.favoritePreferences`, `twitchToolbarOptions`, `twitchToolbarOpacity` et `latencyProfile` ; la politique appartient à [TwitchPreferences.js](../modules/twitch/TwitchPreferences.js). Aucune vue QML, aucun store, catalogue, service, contrat M01/M02 ou lecteur modifié.

1. Relever SHA, VERSION, état Git et versions Qt/Quickshell. En utilisateur non-root sur configuration privée, exécuter `node tests/test_twitch_preferences.js`, modules core/twitch/studio, `./scripts/test-contracts`, `python3 scripts/test-store.py` et `./scripts/test-release.sh`. Le test compare les deux façades et le module pur (valeurs absentes/invalides, bornes, idempotence, repli historique de contour, coexistence lecteur/deux listes/vidéo, champs inconnus et réouverture). Le gate doit réellement réussir (0) pour qualification complète ; un SKIP ne prouve pas l'import QML.
2. Sur copie schéma 1, avec un lecteur historique `favorites`, deux listes `twitch_favorites` et vidéo locale, vérifier F09.02, F09.05, F11.21–24 et F12.01–03. Ancien contour global false : le lecteur sans valeur locale reprend false ; une valeur locale explicite prévaut. Changer opacité, activation du bandeau et profil ; augmenter la police et modifier tri/filtre/repli d'une seule liste, depuis Studio puis son widget. Observer les valeurs et l'indépendance des wid, les deux thèmes, l'aperçu passif, l'absence de changement de canal/lecteur ou de collecte liée à l'ouverture Studio.
3. Sauvegarder puis relancer sur cette copie ; comparer schéma, IDs, positions, paramètres, `pluginSettings`, champs inconnus et préférences. Revenir au commit de base sur une autre copie du snapshot ; le lecteur historique et les listes doivent retrouver les mêmes valeurs. Aucun compte réel ni flux, changement système ou manipulation matérielle sans autorisation ; si nécessaire faire la partie lecture en environnement de test autorisé et distinguer les SKIP. Ne pas réinitialiser une configuration.
4. Retour arrière : conserver l'original, ou revert du lot en restaurant uniquement le code et tests/documents concernés ; aucune conversion ni restauration de données n'est nécessaire entre cette base et le candidat (format identique). La compatibilité avec une version antérieure au support M04/Waveform n'est pas revendiquée.

## Lot 15 — qualification croisée et stabilisation

Lot clos : le mainteneur a confirmé globalement le gate 0, FileView, Lab et la recette réelle des pilotes et leur coexistence (sans journal individuel transmis), voir DEV_STATE. Le conteneur reste à 77 ; aucune dérogation. La matrice demeure la référence des régressions. La clôture des lots précédents sous dérogation ne vaut pas qualification du lot 15. Aucun SKIP accepté par anticipation. Utiliser le même SHA, des copies privées et une session de test compatible ; aucune installation, modification système, accès au compte réel, capture ou manipulation matérielle sans autorisation. Pour chaque ligne, relever SHA, date, environnement, commande, code retour, preuve et PASS/FAIL/SKIP/TIMEOUT. Noter les SKIP individuels même si le lanceur renvoie 0.

### Contrôles automatisés à exécuter sur le candidat

Depuis la racine, en utilisateur non-root :

```bash
git rev-parse HEAD
git status --short
cat VERSION
./scripts/test-contracts
./scripts/test-module.sh studio
./scripts/test-module.sh audio
./scripts/test-module.sh design
node tests/test_waveform.js
node tests/test_devices.js
node tests/test_pilot_coexistence.js
./scripts/test-plugin devices --static
./scripts/test-plugin devices
python3 scripts/lab.py widget demo_meter --fixtures
python3 scripts/lab.py preview demo_meter --fixtures --theme 7
python3 scripts/lab.py tab sample --fixtures
python3 scripts/test-store.py
./scripts/test-release.sh
```

Noter le code immédiatement après chacun des contrôles (0 PASS, 1 FAIL, 77 SKIP). Les modules et la suite globale couvrent aussi fixtures de configuration, catalogue, ressources SVG, backend, Bash et JSON. Conserver les cas Qt ContributionHost, StudioTabs, DeckTarget, DevicesView, AudioPeakBrokerRuntime, PilotCoexistence, StudioPreferences et INI en tant que preuves distinctes ; le smoke sur dashboard vide ne couvre pas les pilotes réels. Le contrôle FileView ci-dessus est indépendant du gate. Pour les prérequis, voir [validation Qt](qa/QML_VALIDATION.md).

### Matrice de sortie

| Domaine | Preuve automatisée | Recette / réserve à lever |
|---|---|---|
| M01 | Registre, refus, déterminisme, commandes et Labs des fixtures | Création/refus/collision en copie de travail (lot 10), aucun chargement d'une déclaration invalide ; aucun nouveau registre. |
| M02 | ContributionHost et Lab widget/aperçu | Deux wid et refus d'intention, navigation/gestes/tiroir (lot 4). M02 ne charge pas automatiquement les widgets persistants natifs ; ne pas présenter le montage en mémoire comme cette capacité. |
| M03 | StudioTabs, DevicesView, Lab tab, INI | Ajout d'onglet sans édition de StudioWindow, quatre natifs, chargement différé, thème/zoom/focus, passivité (lots 5 et 13). |
| M04 | LayoutPersistence, store settings, test-store FileView, INI | Fixture schéma 1, refus et round-trip sur disque, champs opaques, deux wid, sauvegarde/relance/récupération (lot 6). |
| M05 | Suites services, composants audio/Twitch, AudioPeakBrokerRuntime | Unicité et cycle de vie, refus, navigation/lecteur historique, aperçu sans activation (lot 7) ; utiliser doubles ou environnement de test autorisé, distinguer compte/matériel non disponible. |
| M06 | Backend, design, DeckTarget et ressources | Thèmes/contrastes/gestes, capacités et politique écran historique, aucune écriture/commande Device ni activation multi-Deck (lots 8 et 13). |
| Pilotes | Waveform, Devices et PilotCoexistence | Recettes lots 12–14 : deux Waveform, mixeur, Devices simultanés, indépendance M04, broker unique, perte/retour, thème, persistance et aperçu passif. Waveform reste kind natif ; l'API M02 audio et le registre de widgets persistants ne sont pas disponibles. |
| Parallèle / reprise | Preuves Git du lot 14, mêmes arbres, tests communs | Rejouer coexistence réelle ; vérifier guide, contextes et frontières, exceptions natives documentées et analyse élargie pour toute dépendance partagée. |

Les recettes détaillées des lots 4–14 ci-dessous sont référencées, pas remplacées. Reporter les résultats dans DEV_STATE et VALIDATION, séparément par environnement. La fermeture exige le gate strict 0 sur une base compatible, les contrôles complémentaires et les preuves réelles des contrats/pilotes/coexistence ; un simple accord global, les anciens PASS et les doubles ne suffisent pas. Une limite de contrat non levée doit être explicitée et résolue ou faire l'objet d'une décision de périmètre, pas masquée dans le guide. Toute correction doit rester ciblée, avec régression et gate final ; aucun refactoring QML avant gate préalable 0.

La reprise ciblée est activée à la clôture du lot 15, explicitement et de façon synchronisée dans AGENTS, le guide et DEV_STATE. Ne pas étendre le contrat M01/M02 implicitement ; la qualification acceptée porte sur les capacités réellement disponibles, pas sur une API audio générique. Aucun lot 16, adaptateur ou publication stable. Retour arrière : maintenir main ou revert du lot de qualification, sans migration ; les copies de recette restent séparées.

## Lot 14 — validation du parallèle

Lot clos sous dérogation limitée (PR #15, gate 77, recette acceptée globalement). Les contrôles natifs restent à qualifier au lot 15 ; aucun PASS individuel supplémentaire déduit.

1. Relever SHA, VERSION, état Git et versions Qt/Quickshell. Utiliser uniquement des copies privées schéma 1, HOME/XDG isolés ; aucune configuration réelle, compte ou changement des sorties. Les branches Waveform et Devices partent de la même base. Relever leurs diffs, vérifier les périmètres indépendants et comparer l’arbre après intégration dans les deux ordres. Aucun conflit ne doit nécessiter une modification centrale.
2. Sur les branches isolées, exécuter les tests propres : node tests/test_waveform.js, modules audio/core/studio ; node tests/test_devices.js, modules core/studio/design. Sur le candidat intégré, exécuter les deux tests, node tests/test_pilot_coexistence.js, les quatre modules, test-contracts, test-plugin devices --static, test-plugin devices et le gate complet ./scripts/test-release.sh. Relever séparément le test Qt PilotCoexistence, DevicesView, AudioPeakBrokerRuntime, INI et smoke, ne pas déduire un PASS du seul test simulé.
3. Sur copie privée, ajouter deux Waveform avec préférences distinctes et un mixeur, ouvrir Devices dans Studio, sélectionner une autre sortie de test puis masquer/rouvrir et réinitialiser. Vérifier que la projection Devices ne déplace aucune fenêtre et n’altère ni les préférences par wid, ni la capture et le cycle de vie Waveform ; le transfert de moniteur reste unique. Inversement, changer une préférence ou retirer une instance Waveform n’altère pas l’association de test Devices. Simuler perte/ambiguïté d’écran dans les tests, pas sur le système réel.
4. Vérifier thème, zoom, focus, aperçu Waveform passif et onglets natifs, continuité de la page, persistance du dashboard/INI après relance (hors association Devices qui revient au choix de lancement). Contrôler absence de second tracker, lecteur, collecte ou processus métier ajouté. La recette matérielle requiert environnement/autorisation adaptés ; aucun multi-Deck actif.
5. Conserver les preuves, PASS/FAIL/SKIP et SHA de chaque étape. Retour arrière : maintenir main ou revert du lot 14, sans migration ni modification du catalogue ; aucune clôture sans décision de qualification applicable. La qualification réelle complète et l’activation explicite restent au lot 15.

## Devices — reconnaissance et aperçu de rotation

Candidat local Devices, VERSION 0.6.9. Rejouer la recette lot 13 ci-dessous, les ciblés Core/Studio/Design, registre et Lab Devices, `test-contracts`, gate strict. Aucun changement matériel nécessaire pour cet aperçu.

1. Ouvrir Devices : vérifier le scan automatique, les compteurs d’écrans, de modèles inconnus et d’entrées indisponibles. Cliquer « Scanner les écrans » (relecture Qt et probe enrichi en lecture seule, voir étape 5), vérifier le résultat actualisé et le refus hors onglet actif. Sur un Edge réel, relever le modèle Qt, vérifier que le connecteur exact reconnu est indiqué sans modifier la cible de lancement, le choix ou la rotation simulés pour une identité stable. Aucun écran, modèle différent et métadonnées manquantes doivent être distingués. Un écran sans modèle ou un autre 2560 × 720 ne doit pas être reconnu. Doubles Qt/JS : deux Edge, noms dupliqués, modèle manquant et retour ; pas de substitution ni d’inférence tactile.
2. Comparer les caractéristiques à celles rapportées par Qt, dont le numéro de série local (ne pas partager de capture non expurgée), les dimensions, le facteur d’échelle et la densité. Contrôler valeurs inconnues et changement de métadonnées.
3. Choisir 0°, +90°, −90°, +180°, −180° : flèche orientée selon l’angle, rapport largeur/hauteur inversé à ±90° et préservé à ±180°. Tester sans Edge unique ou dimensions valides, masquer/réouvrir et vérifier remise à zéro ; aucune mutation d’écran, du shell ou du stockage. Aperçu uniquement, pas de rotation Niri ni qualification physique.
4. Vérifier thèmes clairs/sombres, zoom, boutons 44 px, focus clavier, défilement et texte long en petite fenêtre ; rejouer `tst_DevicesView.qml` et coexistence. Enregistrer codes du gate et SHA du candidat ; ne pas déduire le rendu de Node.
5. Complément multi-sources : ouvrir Devices et attendre le scan automatique, puis relancer « Scanner les écrans » (un unique probe en lecture seule à la fois, aucun hors onglet actif) ; vérifier les statuts du backend de session, EDID et DDC/CI, le fabricant déclaré, le modèle, la série locale et sa provenance, le produit/EDID, le connecteur/bus/VCP, la taille physique et les modes au milli-Hz contre `niri msg --json outputs`, l'EDID et `ddcutil detect`. Ne pas partager les numéros de série. Contrôler absence ou refus d'un outil/permission sans sudo, métadonnées inconnues, désaccord et doublons avec doubles. Masquer pendant la lecture : résultat écarté et processus annulé, vérifier le nouveau scan automatique après affichage, sans polling.
6. Comparer les modes et valeurs VCP lues (`ddcutil capabilities` et `getvcp` en lecture seule sur le Edge identifié) à l'interface : modifier mode, échelle, rotation, VRR uniquement si supporté et commandes VCP avec valeur/plage ou choix confirmés ; vérifier réel ≠ simulation, refus des valeurs hors limites, reset et nouveau scan. Aucun changement de Niri, luminosité réelle, écran, fichier de configuration ou autre sortie. Exécuter `python3 -m unittest discover -s tests -p test_device_probe.py` sur fixtures uniquement. Contrôler les quatre sections à différentes tailles/zooms et thèmes ; gate 0 et recette réelle nécessaires avant clôture.

7. Correction visuelle : au premier affichage, vérifier le scan immédiatement visible et le statut automatique imminent/en cours ; pendant/après scan, état lisible, bouton de relance. À largeur de contenu ≥ 740 px, cartes Identification/Caractéristiques côte à côte, sinon empilées ; libellés et valeurs lisibles, série et provenance, taille logique/échelle non répétées, mode actuel/préféré fusionné si identique, champs absents regroupés, codes VCP annoncés mais non lus visibles sans contrôle actif. Vérifier les choix réels/simulés distincts et les commandes historiques d’association en bas de page accessibles par scroll. Recette sur capture expurgée et plusieurs tailles/zooms, sans persistance ni écriture système.

8. Portabilité : vérifier les fixtures de session Niri, Sway/wlroots (`wlr-randr`), Hyprland (`hyprctl -j monitors`), KDE (`kscreen-doctor -j`), X11 (`xrandr --query`) et GNOME Wayland sans backend dédié. Sur les postes disponibles, comparer les modes et positions uniquement aux requêtes de lecture du backend ; contrôler absence d'outil et EDID/DDC partiels, résolution DRM sans fréquence non sélectionnable. Vérifier Qt/EDID/DDC indépendamment de Niri, refus des séries contradictoires ou dupliquées et nom différent seulement sur modèle et série uniques. Au lancement de Studio sur un autre onglet, aucun probe avant l'ouverture de Devices ; en ouvrant Devices, un seul scan sans clic (jusqu'à 55 s), après hotplug ou réactivation un nouveau scan, aucun polling. Lab passif sans clic. Les autres WM et X11 app complète restent à qualifier.

## Lot 13 — qualification du pilote Devices

Lot clos sous dérogation limitée du mainteneur (PR #14, gate 77, recette acceptée globalement). Les scénarios demeurent les références de non-régression ; aucun PASS individuel supplémentaire n’est déduit. Voir [DEV_STATE](../DEV_STATE.md).

1. Relever SHA, VERSION, versions de Qt/Quickshell. Utiliser une copie privée compatible schéma 1 et sauvegarder dashboard/INI ; ne modifier ni la session système ni les sorties réelles. Exécuter `./scripts/test-plugin devices --static`, `./scripts/test-plugin devices`, `./scripts/test-contracts`, les ciblés core/studio/design et `./scripts/test-release.sh`. Noter chaque code et DevicesView, DeckTarget, StudioTabs, INI et smoke séparément ; gate 77 n’est pas PASS.
2. Sur Studio, confirmer quatre onglets historiques dans le même ordre, Devices découvert à la première ouverture sans édition de l'hôte. Contrôler la liste des noms natifs et des dimensions rapportées par Qt (pas résolution physique), tactile inconnu ; si aucun écran ou nom ambigu, indiquer l'absence/refuser le choix. Dans le Lab hors écran, les écrans sont virtuels ou absents, non une qualification matérielle.
3. Vérifier la configuration de lancement et le repli Studio historique ; choisir une autre sortie disponible en test, constater la projection et la prévision Studio sans déplacer de fenêtre. Masquer/réouvrir et changer d'onglet : choix local conservé ; relancer : retour à la valeur de lancement. Tester la perte, ambiguïté et retour via doubles Qt/JS sans changer les sorties réelles. Deux cibles Deck distinctes et connues plus Studio unique donnent un diagnostic positif, jamais une seconde instance active.
4. Parcourir Devices à 900 × 600 et en grande fenêtre, 75/100/125/150/200 %, Studio Minimal, Nord et Arctic Light ; tester clavier, focus, scroll, tactile/souris, libellés longs, sélection/refus. Vérifier qu’aucun widget, lecteur, collecte ou processus métier supplémentaire ni écriture de dashboard/INI ne résulte de l’ouverture, du choix et du retour ; les comportements des quatre onglets, le thème et le choix d’écran historiques restent intacts.
5. Pour le retour arrière, conserver main ou revert du lot ; fichiers de configuration compatibles et aucune migration. Ne pas fusionner avant décision de qualification applicable. Le rendu, les instances multiples, la coexistence et les autres lots restent hors des preuves de ce pilote.

## Lot 12 — recette du pilote Waveform à rejouer

Lot accepté globalement sous dérogation limitée (gate 77), sans détail individuel de recette communiqué. Les scénarios restent à rejouer pour lever les réserves.

- Relever SHA, VERSION, versions de Qt/Quickshell. Utiliser une copie privée du dashboard, sans modifier la configuration réelle ni accéder à un compte. Réserver les manipulations audio réelles au poste autorisé.
- Lancer `node tests/test_waveform.js`, les modules core/audio/studio/design et `./scripts/test-release.sh`. Relever AudioPeakBrokerRuntime (transfert, réinscription et destruction) et les contrôles INI, lint, smoke séparément ; gate 77 n’est pas PASS.
- Ajouter deux Waveform (dix formes) sur deux pages. Avec une sortie ou application de test, vérifier source automatique, source explicite non ambiguë, disparition/retour, silence vs indisponible et MONO/FL-FR. Modifier gain, forme, réactivité, densité, maintien/halo/symétrie ; vérifier l’indépendance, le rendu stationnaire, les tailles min/max, les thèmes sombre et clair, et la relance avec préférences persistées. Avec copie legacy de PR #1, vérifier le fallback avant édition et le champ original intact après sauvegarde. Aucun changement de volume/mute/routage par Waveform.
- Ajouter le mixeur et le tiroir : un seul moniteur activé par nœud en même temps, transfert au retrait du propriétaire, arrêt du dernier consommateur, aucune capture à l’aperçu ou hors page. Observer le compteur/diagnostic sur poste compatible sans enregistrer le son ni journaliser les identités privées. Vérifier gestes, Overview, navigation, continuité Twitch/vidéo, volume/mute du mixeur et absence de régression. L’aperçu est un exemple statique.
- Retour arrière : sauvegarder la configuration enrichie ; maintenir une copie compatible sans kind audio_waveform pour un catalogue antérieur au lot 12. Ne pas réinitialiser le dashboard.

## Lot 11 — qualification documentaire avant fusion

- Vérifier le SHA de base et le candidat ; confirmer que seuls les documents du périmètre changent, avec identité des blobs et modes de tous les fichiers non documentaires, VERSION incluse. Vérifier les liens et ancres ajoutés/modifiés et le diff.
- Relire le [guide](EXTENSION_DEVELOPMENT.md) et le [modèle de contexte local](templates/PLUGIN_CONTEXT.md) : cas d’une vue locale sans service, cas de dépendance déclarée mais non injectée, et cas d’une modification partagée (store, hôte, service ou contrat) imposant analyse élargie et coordination. Vérifier que la reprise ciblée reste inactive et que les lots 12–15 ne sont pas engagés.
- Exécuter `./scripts/test.sh` sur base et candidat lorsque possible ; relever les codes et résultats dans DEV_STATE. Qt, INI, smoke, gate strict et recette matérielle non relancés pour le seul lot documentaire selon RELEASE. Ne pas modifier VALIDATION.txt ni transformer les SKIP antérieurs en PASS.

## Lot 10 — Commandes des extensions à rejouer après clôture sous dérogation

1. Relever le SHA, la version de Qt et celle de Quickshell. Utiliser une copie de travail temporaire sans compte ni données réelles. Exécuter les [commandes de développement](../plugins/README.md) une par une. Ne pas publier les deux exemples.
2. Vérifier les deux dossiers générés, les contrôles statiques et la suite de contrats. Répéter la création de mesure. Attendre 1 et des fichiers inchangés. Vérifier que `./scripts/create-plugin widget cpu` refuse la collision sans créer de dossier.
3. Relever séparément les montages hors écran du widget, de l’aperçu et de l’onglet sans `--fixtures`. Les cas Qt `test_directory_url` contrôlent le montage avec et sans séparateur final dans les deux hôtes. Sur Wayland, fermer chaque fenêtre avant la suivante. Vérifier le texte mesure ou panneau, le contraste des thèmes 0, 7 et 2, le redimensionnement et la passivité de l’aperçu.
4. Exécuter `./scripts/test-release.sh` avec les exemples présents pour inclure leurs vues dans le lint. Consigner les codes et les SKIP. Vérifier que seuls les deux dossiers d’exemple ont été ajoutés dans la copie.

## Lot 9 — Lab à rejouer après clôture sous dérogation

1. Relever le SHA, lancer `./scripts/test-module.sh core` puis `./scripts/test-release.sh`. Distinguer les doubles Python et Node du test Qt ContributionLab et du smoke général sur dashboard vide.
2. Exécuter les [trois exemples du Lab](../lab/README.md) hors écran. Chacun doit charger la vue, renvoyer 0 et se fermer. Un ID absent ou un chemin à la place du kind doit renvoyer 1 avant chargement. Vérifier les diagnostics et l’absence de lancement du shell de production.
3. Sur Wayland, répéter avec `--show`, observer les valeurs simulées et les thèmes 0, 2 et 7, redimensionner, vérifier contraste, découpage et fermeture. L’aperçu reste passif. Aucun compte, réglage réel, lecteur ou opération audio. Relever chaque résultat séparément.

## Lot 8 — Deck et écran natif à rejouer après clôture sous dérogation

1. Relever le SHA et exécuter `./scripts/test-module.sh core`. Le [test de contrat](../tests/test_deck_target.js) compare la projection aux bindings simulés du shell, y compris les noms en double, le repli Studio et la disparition puis le retour de la cible. Aucun écran réel nécessaire.
2. Exécuter `./scripts/test-release.sh`. Distinguer lint, composants (relever DeckTarget::test_native_properties), INI disque et smoke. Le test Qt utilise un objet local et le smoke deux sorties virtuelles. Aucun des deux ne qualifie le tactile physique.
3. Sur une session de test compatible déjà configurée, vérifier F12.09 sans modifier les sorties. Observer le Deck sur la sortie demandée, Studio sur une sortie distincte si disponible et le canvas centré. Relever les limites ou SKIP. Simuler les déconnexions dans les tests uniquement. Aucun essai de plusieurs Decks ni de périphérique externe requis.

## Lot 7 — M05 à rejouer après clôture sous dérogation

Consigner le SHA de la branche, les versions Qt et Quickshell, le résultat de chaque étape et les écarts. Utiliser une copie privée compatible schéma 1, sans Waveform, sans modifier le système. Un compte de test ou une manipulation matérielle nécessite une autorisation distincte. Sans autorisation, noter SKIP.

1. Lancer `./scripts/test-release.sh`. Relever séparément hors interface, lint, composants (dont TwitchFavoritesWidgetRuntime, TwitchFavoritesSharedRuntime, AudioRouting et StereoMeter), INI disque et smoke. Conserver les SKIP individuels. Le smoke sur dashboard vide ne couvre pas les cas suivants.
2. Sur un Deck, partir sans consommateur. Ajouter une puis deux métriques système et Twitch sur deux pages. Relever les démarrages de monitoring.py et collector.py twitch sans journaliser les arguments privés. Un processus par domaine demandé, aucun redémarrage au changement de page, en Overview ou au retrait du premier consommateur. Retirer le dernier et vérifier l’arrêt après le prochain watchdog.
3. Sans lecteur, ouvrir et fermer l’aperçu Studio, puis activer une et deux listes. Vérifier zéro opération en aperçu seul, un seul chargement à froid, un seul rafraîchissement partagé par échéance de 60 s. Retirer une liste pendant une opération puis la dernière. La transaction globale peut finir, sans demandeur détruit ni nouveau cycle. Vérifier la gestion Studio explicite sans abonnement aux profils. Dans les tests Qt sur doubles, contrôler le retrait du demandeur dès fermeture, le passage du service à null puis son remplacement, sans réabonnement de l’aperçu ni relance de lecture.
4. Ajouter le lecteur historique. Sur compte de test autorisé, vérifier refus occupé ou absent sans navigation, clic accepté sur un direct, premier rendu et continuité hors page, en Overview et après retrait du favori. Compter un seul lecteur et au plus un relais selon profil. Vérifier que l’import et la seconde liste ne changent pas le canal actif.
5. Avec deux commandes MPRIS, changer de lecteur entre appui et relâchement. Aucun ordre vers la nouvelle cible. Vérifier la pause hors page de la vidéo locale. Sur deux sorties autorisées, tester perte et retour de la cible explicite, mute de protection, mute volontaire et indépendance par wid selon la recette audio ci-dessous. Aucun tracker, lecteur ou capture supplémentaire en aperçu.

Rattacher les observations aux critères [M05](contracts/modular-boundaries.md#validation). Les doubles et comptages dans les sources ne mesurent ni les processus réels ni le routage physique.

## Lot 6 — M04 à rejouer après clôture sous dérogation

1. Relever SHA, VERSION, état Git et versions Qt/Quickshell. Arrêter le shell de test avant copie. Utiliser uniquement un HOME/XDG privé et une copie de configuration, sans compte ni données réelles. Sauvegarder le JSON et les INI de test hors du dossier courant.
2. Exécuter `./scripts/test-module.sh core` puis `./scripts/test-release.sh`. Exécuter aussi `python3 scripts/test-store.py` en utilisateur non-root. Laisser [store-m04.qml](../store-m04.qml) à la racine du dépôt pour que Quickshell puisse résoudre core. Ce contrôle indépendant du gate lance deux fois Quickshell hors écran, sans Sway ni services du Deck, dans un environnement temporaire. Il teste les refus, deux valeurs indépendantes, le fichier écrit par FileView et la relecture après relance. Conserver son résultat séparément. Le test JS sur disque temporaire ne qualifie pas FileView. Relever séparément les codes et la preuve INI.
3. Placer une copie de [dashboard-m04.json](../tests/fixtures/dashboard-m04.json) sous le nom dashboard.json dans la configuration isolée. Avec le vrai shell, renommer puis réordonner les pages, changer uniquement la police de la première liste, masquer Studio, arrêter et relancer. Contrôler dans le JSON puis à l’écran les IDs, la géométrie, les deux polices indépendantes, le thème et le choix audio absent. Vérifier les champs future*, opaque, la version 7 inchangée, la sélection audio vide explicite et l’absence de création implicite de pluginSettings pour b.
4. Sur copies distinctes, remplacer le kind video par un type absent puis essayer un document tronqué. Vérifier la suspension de sauvegarde et l’identité octet par octet du fichier après relance. Ne pas confirmer de réinitialisation. Vérifier séparément le statut d’erreur sur une destination de test non inscriptible.
5. Arrêter le shell, restaurer les sauvegardes de test et comparer les fichiers. Relancer sur ancienne configuration compatible sans paramètres ajoutés. Ne jamais confier l’original enrichi à une ancienne version. Consigner les résultats et les contrôles non exécutés.

## Lot 5 — M03 à rejouer après clôture sous dérogation

1. Relever SHA, état Git, VERSION, versions Qt et Quickshell. Sur copie privée compatible, exécuter `./scripts/test-module.sh studio`, `./scripts/test-module.sh design` puis `./scripts/test-release.sh`. Conserver les codes, détails de StudioTabs, StudioSelectionFocus et INI disque, warnings, SKIP et smoke.
2. Sans extension, ouvrir, masquer, rouvrir Studio. Vérifier les quatre panneaux natifs dans le même ordre, la conservation de leur état, le retour en haut au changement et le défilement local. Tester Entrée, Tab, Échap, clic répété sur Pages, Suppr sur sélection puis annuler, gestionnaire de favoris et fin de prévisualisation à la sortie.
3. Dans une copie de test distincte sans contribution active (écarter temporairement le dossier Devices de cette copie uniquement), copier le seul dossier `tests/fixtures/plugins/panel` sous `plugins/` puis relancer. Vérifier `python3 core/plugin_registry.py`, puis le cinquième onglet Exemple et son texte « Exemple M03 · sample ». Aucun changement de StudioWindow. Contrôler le premier chargement, l’inactivité au masquage et la conservation de la page avec le test Qt StudioTabs. Relancer sans la fixture et vérifier le retour aux quatre natifs.
4. À 900 × 600 et en grande fenêtre, parcourir au clavier, à la souris et au tactile à 75, 100, 125, 150 et 200 %. Contrôler le débordement horizontal, le focus, les contrastes Studio Minimal, Nord et Arctic Light, la molette, les popups et le zoom unique. Vérifier le suivi du thème et la persistance INI après relance.
5. Contrôler sur copie isolée sans compte réel que le simple aperçu ne démarre ni lecteur, ni collecte, ni commande, ni écriture. Vérifier la continuité d’une lecture existante si disponible. Distinguer validation automatique, recette et matériel dans le relevé.

## Lot 4 — complément M02 à exécuter

Sur la branche, lancer `./scripts/test-release.sh`, relever les trois phases Qt et vérifier que ContributionHost est exécuté. Vérifier deux wid, copie des métriques, refus des intentions périmées, aperçu passif et retrait du registre. Sur Deck, rejouer F03/F06/F09 avec déplacement, swipe, Overview, retour de page et ouverture du tiroir. Contrôler gestes et focus, dimensions et thème, lecture Twitch continue, pause vidéo locale et absence de lecteur doublé. Ne jamais enregistrer le kind de test dans le dashboard.

## Règles de qualification permanentes

Appliquer [AGENTS](../AGENTS.md), la [procédure Qt](qa/QML_VALIDATION.md) et les critères du lot dans [ROADMAP](ROADMAP.md). La recette fonctionnelle se rattache aux IDs de [FUNCTIONALITIES](FUNCTIONALITIES.md) ; distinguer preuves automatisées et recette réelle.

| Statut | Signification |
|---|---|
| PASS | Contrôle effectivement exécuté et réussi sur l'état identifié. |
| FAIL | Contrôle exécuté et échoué ; conserver la cause et corriger/retester. |
| SKIP | Contrôle non exécuté, ignoré ou indisponible ; préciser la raison. |
| TIMEOUT | Délai dépassé, résultat incomplet ; préciser le contrôle et le délai si connu. |
| SKIP accepté | SKIP couvert par une dérogation utilisateur explicite et applicable, jamais PASS. |
| Non relancé | Contrôle non répété sur une livraison documentaire ; résultat antérieur distinct, pas un nouveau PASS. |

Le gate strict renvoie 0 si tous les contrôles demandés réussissent, 1 si un contrôle échoue (y compris timeout interne signalé comme erreur), 77 si au moins un contrôle est indisponible sans échec. Un timeout de la commande englobante est distinct du code du gate. Ne pas inventer un code de sortie ni des chiffres absents. Un FAIL prime sur un SKIP ; un gate 0 ne prouve pas la recette matérielle. Un lint réussi ne prouve pas l'instanciation, et un test Qt offscreen ne prouve ni le rendu Wayland réel ni les gestes ou périphériques physiques.

### Dérogations et qualification utilisateur

Pour chaque dérogation, noter dans `DEV_STATE.md` : demande ou accord explicite, date, lot et état des sources, contrôle couvert, raison, durée/condition d'expiration, contrôles restant exigés. La dérogation smoke alpha.1 est **historique et expirée** pour les autres lots. Aucun Sway ou paquet supplémentaire n'est imposé sur le poste utilisateur ; l'indisponibilité reste visible dans la qualification.

Associer les preuves à la version et à l'état précis du code. Une validation globale communiquée par l'utilisateur peut être consignée comme telle, sans en déduire un PASS par contrôle, un nombre de tests ou une nouvelle dérogation. Toute modification ultérieure exige la requalification adaptée. Pour un gate préalable à un refactoring QML, obtenir 0 sur un environnement compatible sauf accord explicite et limité ; sinon reporter le refactoring et poursuivre les autres travaux autorisés.

### Recette UI transversale

Pour toute surface modifiée, appliquer les exigences du [Design System](DESIGN_SYSTEM.md) : thème actif, contrôles habillés y compris popups, focus/contraste, taille logique et tactile, défilement et fermeture, zoom, petits/grands widgets, interaction souris et tactile, cohérence Deck/Studio et aperçu passif. Consigner ce qui a réellement été contrôlé. Les simulations statiques ne remplacent pas cette recette.


## Correctif visuel 0.6.9 — thème et dimensions

- Dans un petit puis un grand widget dédié, ouvrir ⋯ en consultation et en édition. Le panneau se centre dans la fenêtre, largeur jusqu’à 720 px en consultation et 960 px en édition (hauteur disponible), reste dans les limites disponibles et ne se limite pas à la surface du widget. Les champs/options ont 56 px de hauteur logique, texte 18 px ; titre, libellés, fonds et bordures suivent le thème effectif.
- Tester EdgeDeck Original, Nord, Arctic Light puis les autres thèmes : vérifier champs, choix de liste/grille, tri, statut, groupes, survol/focus, texte désactivé, menus déroulants, confirmations et profil hors ligne. Aucun fond blanc natif en thème sombre ; contraste conservé en thème clair.
- Avec beaucoup de favoris (ex. 378) et une petite fenêtre, vérifier défilement en édition, accès au bouton Fermer sans défilement, clic/tactile dans les listes déroulantes, fermeture par changement de page, retour à la liste et persistance des préférences. Vérifier qu’aucune mutation ou lecture n’est déclenchée par la seule ouverture/fermeture. L’aperçu Studio demeure passif.
- Exécuter lint et composants Qt (cas `TwitchFavoritesWidgetRuntime::test_themed_settings_geometry`), puis gate strict. Hors interface PASS dans le conteneur ; runtime Qt/Wayland non exécuté.

## 0.6.9 — réglages et organisation depuis Studio

- Dans Pages et widgets, sélectionner une liste Favoris Twitch ; dans l’inspecteur, modifier la taille du texte (12, 14, 32 px), mode, tri, statut et recherche. Vérifier l’aperçu passif et le Deck, y compris les lignes et la grille à grande police. Entrée/Tab valide la recherche ; Échap annule. Changer de widget au milieu d’une saisie : aucun report vers une autre instance.
- Avec deux widgets, vérifier que les préférences sont indépendantes, persistées après redémarrage, et que les changements effectués sur le Deck se reflètent dans l’inspecteur. Déplier tous les groupes et effacer la recherche depuis Studio. Le test Qt `StudioFavoritePropertiesRuntime` contrôle le choix Audience même si l’index courant est encore Manuel, les indices invalides sans écriture et le changement de widget.
- Dans Pages et widgets → Gérer les favoris Twitch (également accessible depuis l’inspecteur), ouvrir la fenêtre sans widget actif. Vérifier chargement local si nécessaire, aucun lancement de lecture ou collecteur de profils par la fenêtre, thème Studio, fermeture, sélection et opérations via Organiser / importer : créer/renommer/réordonner/supprimer des groupes, ajout/import, déplacement et retrait confirmés. Vérifier la répercussion sur les listes du Deck, sans couper le lecteur. Les réglages de cette fenêtre ne modifient pas les préférences d’un widget.
- Tester petit et grand écran, thème sombre/clair, souris et tactile. La fenêtre d’organisation vise 960 px et toute la hauteur disponible moins les marges ; le bouton Fermer reste hors du scroll. Exécuter `TwitchFavoritesWidgetRuntime` et `StudioFavoritePropertiesRuntime` via le script composants. Vérifier également la destruction des clients et du gestionnaire pendant une opération : désinscription et demandeur libérés sans TypeError ; aucune collecte additionnelle.

## v0.6.9 — organisation des favoris

1. Sur une copie des réglages, lancer `python3 scripts/test-qml.py lint`, `python3 scripts/test-qml.py components`, puis `./scripts/test-release.sh`. Relever les statuts sans assimiler SKIP à PASS. Si la configuration provient de la branche Waveform, utiliser une copie privée compatible excluant uniquement `audio_waveform` (voir [dépannage](TROUBLESHOOTING.md#dashboard-vide-après-changement-de-branche)), préserver l’original, puis sauvegarder les favoris et audio legacy avant toute mutation.
2. Dans deux widgets dédiés, Éditer → ⋯ : créer deux groupes dont un vide, renommer puis réorganiser. Non classés ne peut pas être supprimé. Sélectionner plusieurs chaînes et les déplacer vers un groupe. Supprimer ce groupe : mêmes favoris dans Non classés, ordre relatif conservé, aucune exclusion.
3. Dans ⋯, sélectionner tri Manuel et vider la recherche ; en édition, faire glisser les poignées ↕ de chaînes ou groupes vers une ligne ou un en-tête (déplacement en fin du groupe). Tester souris et tactile. En recherche ou tri non manuel, aucun drag. Vérifier ordre strict en édition, directs prioritaires en consultation.
4. Tester recherche chaîne/groupe, filtre direct/hors ligne/inconnu, tris, liste/grille et repli. Dans une deuxième instance, modifier les préférences indépendamment et vérifier leur restauration après redémarrage, sans impact sur l’organisation globale.
5. Ajouter une chaîne, importer via compte existant, retirer plusieurs chaînes avec une seule confirmation, réimporter : exclusions persistantes et aucun doublon. Annuler une confirmation : rien ne change. Le lecteur actif continue, même après retrait du favori en cours.
6. Toucher une chaîne hors ligne : profil minimal sans lecture ; toucher un direct : lecteur historique. Vérifier absence de collecte redondante, aperçu Studio passif, gestes globaux, petits/grands widgets et huit thèmes. Consigner toute limitation de rendu ou interaction.

## v0.6.8 — widget dédié (historique, qualification globale utilisateur acquise)

1. Exécuter `python3 scripts/test-qml.py lint` puis `python3 scripts/test-qml.py components` (nouveau test `TwitchFavoritesWidgetRuntime`, INI sur disque). Relever les statuts ; le gate strict reste distinct. Aucun nouveau paquet demandé.
2. Sur une copie du dashboard, conserver le lecteur historique Twitch favoris · stream + chat. Créer une autre page et ajouter « Favoris Twitch · liste » dans le catalogue Twitch de Studio. Vérifier affichage, taille, défilement et persistance après relance. Créer une deuxième liste : mêmes favoris et statuts.
3. Vérifier la priorité aux directs, les avatars, noms, catégories et audiences ; hors ligne et inconnu ne sont pas confondus. L'aperçu Studio montre le cache (initiales) sans lancer de collecte/lecture. Sans cache, message explicite.
4. Pendant un flux, revenir sur la liste, ouvrir/fermer Studio, importer depuis le lecteur : aucun changement de stream non demandé. Toucher un direct : le lecteur existant reçoit la sélection et sa page devient active ; le nouveau widget ne crée aucun lecteur. Hors ligne/inconnu : pas de lancement. Sans lecteur : message explicite.
5. Vérifier la continuité hors page, l'absence de processus favoris redondant, les gestes globaux et la synchronisation après ajout/retrait/import. Les groupes et modes avancés sont hors périmètre.

## v0.6.8-alpha.1 · Favoris partagés (recette réelle complémentaire non exécutée)

Lancer `./scripts/test-module.sh twitch`, `./scripts/test.sh`, `./scripts/test-release.sh` et, pour isoler les étapes Qt, `python3 scripts/test-qml.py lint` et `python3 scripts/test-qml.py components`. Le nouveau test QML utilise de vrais contrôleurs et des workers factices, en HOME privé ; aucune donnée Twitch réelle. Dérogation utilisateur : smoke Quickshell SKIP accepté, sans Sway/swaymsg, le gate strict peut rester 77 ; ne jamais déclarer le smoke PASS.

Résultats cumulés : hors interface PASS ; lint, composants et écriture INI PASS rapportés sur le poste utilisateur le 13 décembre 2026. La recette suivante n’a pas été exécutée ; elle ne constitue pas un PASS de flux réel.

Sur le dashboard existant, avec deux widgets Favoris (même page puis pages différentes) :

1. Redémarrer avec des favoris migrés et vérifier liste, ordre, IDs résolus ou conservés non résolus ; vérifier après nouveau redémarrage. Vérifier la disponibilité des favoris locaux sans réseau et le statut inconnu plutôt que hors ligne si la requête échoue.
2. Ajouter, choisir et retirer depuis A ; vérifier immédiatement liste/selection/tri dans B, y compris après changement de page. Inverser les rôles. Vérifier que les commandes concurrentes sont bloquées pendant une transaction et qu'une erreur ne change pas la liste. Fermer puis recréer une instance pendant une opération.
3. Lancer deux lectures distinctes si disponibles. Sélectionner une autre chaîne dans B puis retirer depuis B le favori lu dans A (puis le dernier favori). A doit garder sa vidéo, son canal de chat, son zoom et ses retries ; Stop reste disponible. Modifier la qualité dans A : même canal. Vérifier que le canal mémorisé à la première image est bien celui lu, non la sélection globale. Aucune lecture déclenchée par une suppression ni par l'ouverture du Studio.
4. Vérifier un seul worker profils et un seul worker état à la fois, cadence de 60 s si au moins un widget actif, pas de polling profils sans widget actif. Vérifier la reprise initiale déjà existante et le live hors page, ainsi que gestes, tiroir, confirmation et chat (réception/saisie cohérentes).

Consigner PASS/FAIL/SKIP/TIMEOUT par contrôle. Les simulations JS ne valident pas le rendu Qt ni les flux réels. Voir [DEV_STATE.md](../DEV_STATE.md).

## v0.6.5 · États visuels de Studio

Lancer les modules design et studio puis ./scripts/test-release.sh. Parcourir Studio Minimal, Nord et Arctic Light. Tester Tab, Maj+Tab, survol, pression, désactivation et sélection de texte. Vérifier les pistes, les menus audio et thème à 75, 100, 125, 150 et 200 %. Comparer les aperçus en mode indépendant et synchronisé.

## v0.6.4 · Fenêtre Studio

Lancer ./scripts/test-module.sh studio et ./scripts/test-release.sh. Dans Studio, parcourir les quatre onglets à 75, 100, 125, 150 et 200 %. Contrôler le retour en haut, le défilement libre, les raccourcis de zoom et leur persistance. Vérifier Suppr après création de page, dans un champ texte et sur un widget. Tester les deux modes de thème et la réouverture depuis la zone de notification.

## v0.6.3.6 · Contrôleur du chat Twitch

Lancer ./scripts/test-module.sh twitch et ./scripts/test-release.sh. Comparer le chat du compte et celui d’une autre chaîne. Enchaîner A, B, A et vérifier les messages, badges, emotes et réponses. Masquer le chat, changer de page puis revenir. Remonter le fil et vérifier le compteur avant de reprendre le direct.

## v0.6.3.5 · Contrôleur de lecture Twitch

Lancer ./scripts/test-module.sh twitch et ./scripts/test-release.sh. Sur le poste, comparer le délai de première image et le décalage sur une horloge. Changer rapidement de chaîne, vérifier le son, le changement de qualité en sourdine, les statistiques et l’arrêt pendant une reconnexion. Contrôler aussi les profils stable et ultra.

## v0.6.3.4 · Contrôleur des favoris Twitch

Lancer ./scripts/test-module.sh twitch puis ./scripts/test-release.sh. Sur le poste, contrôler la reprise avec le dernier live disponible, hors ligne et sans favori disponible. Choisir une chaîne pendant le chargement. Retirer un autre favori puis celui en cours. Vérifier les gestes du tiroir, les statistiques et le chat.

## v0.6.3.3 · Limites de déplacement des statistiques

À 2560 × 720, avec un canevas 1280 × 360 agrandi deux fois et un widget à échelle 1, déplacer le panneau aux quatre coins de la zone vidéo. Vérifier la dernière ligne par défilement vertical et refaire le test chat masqué.

## v0.6.3.2 · Gestes Twitch

Tester les quatre bords de la vidéo avec plusieurs tailles de widget. Balayer verticalement le tableau puis la zone vidéo extérieure. Vérifier le glissement sur le haut du chat, la couverture de sa zone de saisie, une sélection après défilement et la fermeture par toucher extérieur. Contrôler le tiroir général hors chat et avec chat masqué.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

Vérifier la reprise après redémarrage avec dernier live disponible puis hors ligne, aucun direct, changement manuel et page inactive. Vérifier la priorité des gestes sur le titre, la liste et les zones extérieures. Contrôler le tiroir avec peu et beaucoup de favoris, chat masqué, clavier et barre ancrée.

## v0.6.3.0 · Prototype Twitch faible latence

Sur une même chaîne, comparer Low et Stable. Vérifier le transport, le temps de démarrage, le décalage sur une horloge visible et la stabilité pendant cinq minutes. Tester son, zoom, chat, changement de page, de chaîne et de qualité. Après arrêt, vérifier la disparition du processus native_favorites.py relay. Le repli direct est testé avec des doubles de contrôle.

## v0.6.2.5 · Attente de la première image

Pendant l’attente de la première image, waiting_video relève toutes les cinq secondes le statut Qt, le tampon, la position, les pistes, le compteur de signaux vidéo et les dimensions du récepteur. video_received clôt la mesure. Une taille connue ne garantit pas la réception d’une image. Les durées de démarrage ne mesurent pas la latence du direct. Comparer à qualité fixe Stable et Low Latency avec la même chaîne. Contrôler la disparition des ouvertures répétées et le maintien des erreurs.

## v0.6.2.4 · Diagnostic Twitch

Comparer les profils à qualité fixe avec le tableau ouvert et fermé. Vérifier la fermeture en changeant de page, le zoom, le chat et la conservation des erreurs HLS. Relever les durées sans URL ni jeton.

## v0.6.2.3 · Suppr après création

Après **+ Nouvelle page** ou **+ Exemple Monitoring**, la liste défile jusqu’à la nouvelle page et Suppr la cible immédiatement. Si la création échoue, le bouton garde le focus. [Recette de 12 contrôles](qa/edgedeck-studio-v0.6.2.3-recette.html). Tester sur une copie avec confirmation activée.

## v0.6.2.2 · Focus et touche Suppr

Ouvrir le [formulaire de 12 contrôles](qa/edgedeck-studio-v0.6.2.2-recette.html) et exporter le bilan texte avant de fermer. Utiliser une copie avec deux pages et la confirmation activée. Annuler tous les dialogues. Le test Qt Quick associé est `tst_StudioSelectionFocus.qml`.

## Recette ciblée v0.6.2.1

Ouvrir le [formulaire de 24 vérifications](qa/edgedeck-studio-v0.6.2.1-recette.html) dans un navigateur. Chaque ligne propose Réussi, Échec ou Ignoré et une note. Exporter le bilan texte avant de fermer. Le stockage local dépend du navigateur et du chemin du fichier. Aucun envoi réseau. Une version PDF remplissable accompagne la livraison.

1. Noter les valeurs actuelles et utiliser une copie de configuration. Vérifier les deux sélecteurs et les huit thèmes communs.
2. Choisir deux thèmes très différents puis tester la synchronisation, le redémarrage et la restauration du choix local.
3. Vérifier la lisibilité, les menus et le clic réel au zoom de 75 à 200 %. Tester les confirmations sur des exemples temporaires et annuler.
4. Vérifier les réinitialisations séparées, la fidélité des aperçus et la continuité des services. Restaurer les réglages habituels.

La matrice comprend 8 × 9 configurations indépendantes et 8 synchronisées sur chacun des cinq zooms. Les vérifications automatiques des bindings ne remplacent pas les gestes physiques.

## Recette ciblée v0.6.2

Sauvegarder le dashboard et les favoris avant tout essai. Utiliser des cibles jetables. Une configuration dashboard séparée ne sépare pas les favoris Twitch. Éviter de partager des journaux privés.

1. Charger une copie d’un dashboard v0.6.1 sans confirmDeletion. Vérifier les pages, les positions, les routes, les thèmes et la confirmation active.
2. Dans Studio, sélectionner un widget dans l’aperçu, appuyer sur Suppr. Contrôler le libellé et le focus sur Annuler. Cocher « Ne plus afficher », faire Échap, vérifier que la demande revient et que la case est vide.
3. Confirmer le retrait d’un widget jetable par le bouton. Vérifier les autres objets. Maintenir Suppr au clavier et vérifier une seule action.
4. Supprimer une page de test depuis la liste puis essayer la dernière page. Tester un changement de page par IPC pendant un dialogue. Aucune autre page ne doit être effacée.
5. Contrôler indépendamment Suppr, Retour arrière et les sélections dans le nom de page, une saisie numérique, le login Twitch et le chat. Tester aussi le clavier virtuel.
6. Dans l’Overview, tester tap, glisser, maintien suivi d’un glisser, maintien immobile puis bouton ou Suppr, dans les deux modes. Supprimer une page non active et vérifier la continuité de la page actuelle.
7. Ouvrir les favoris, sélectionner une ligne par ↑ ou ↓, puis Suppr. Vérifier le login avant de confirmer. Tester aussi Retirer. La lecture seule ne doit rien effacer. En cas d’échec du worker, la préférence reste inchangée.
8. Confirmer une suppression avec la case cochée. Vérifier que la confirmation est désactivée après redémarrage, la réactiver depuis Interface Studio puis contrôler le retour du dialogue. Les confirmations de déconnexion et de configuration corrompue restent indépendantes.
9. Vérifier la lisibilité et les clics sous les huit thèmes et aux zooms 75, 100, 125, 150 et 200 %. Contrôler que le fond modal bloque les gestes.
10. Vérifier la navigation, le mixeur, les lecteurs, les collecteurs et le chat avec la recette v0.6.1.

## Recette ciblée v0.6.1

Comparer les deux versions successivement sur Niri avec le même dashboard sauvegardé. Conserver les journaux localement et masquer les données privées. Relever les avertissements QML, erreurs de binding et processus après chaque transition. Utiliser une configuration de test pour les suppressions.

1. Démarrer avec le XENEON EDGE connecté, ouvrir puis masquer Studio. Vérifier les pages et widgets existants.
2. Partir d’un dashboard vide. Ajouter un moniteur, un résumé puis un second moniteur. Vérifier une seule collecte, les valeurs et l’historique. Retirer les widgets un à un et constater l’arrêt au dernier retrait.
3. Vérifier que viewers active les statistiques, favorites le chat et twitch les deux. Contrôler les valeurs, les messages et la continuité de lecture pendant les changements de page.
4. Sur une session de test, arrêter uniquement le collecteur de test identifié. Au prochain contrôle de 5 s, vérifier sa reprise unique. Retirer son dernier widget et attendre deux contrôles sans reprise. Le chat reste indépendant.
5. Contrôler swipe, wrap, geste trois doigts, Overview et réorganisation, tiroir, barre ancrée, clavier virtuel et indicateur.
6. Contrôler MPRIS, mixeur, mute, vumètres gauche puis droite, routes par wid et conservation après redémarrage. Ne pas modifier le graphe.
7. Tester Studio, Overview, précédent, suivant, masquage, sortie via IPC et tray. Vérifier audioOutputs puis audioRoute et audioReset sur un lecteur de test en rétablissant son choix initial.
8. Quitter, vérifier l’absence de workers orphelins et relancer. Vérifier le schéma 1 et les choix enregistrés. Comparer les journaux avec la référence.

Les tests Node simulent les processus. Le scénario Qt DashboardRequirements change les types à effectif constant et contrôle les notifications. Le smoke à vide ne couvre pas les collecteurs actifs.

## Recette ciblée v0.6.0

- Vérifier `cat VERSION` et exécuter `./scripts/test.sh`, puis `python3 -m unittest discover -s tests -p test_backend_boundaries.py` : aucun échec. Les tests utilisent des répertoires temporaires et des réponses HTTP fictives. `./scripts/test-release.sh` couvre aussi les contrôles Qt et smoke disponibles ; SKIP 77 n’est pas PASS.
- Après arrêt de l’ancienne instance, sauvegarder les réglages (sans les partager), relancer le shell : même démarrage, pages, thème, favoris, sorties audio et vues Studio. Aucun changement de comportement attendu.
- Vérifier le statut du compte existant dans Studio sans réautorisation ni déconnexion ; lecture du chat propre et favoris, avatars, statut live/hors ligne et changement de chaîne, continuité de lecture et statistiques de la chaîne. Vérifier une reprise de connexion lors d’un incident naturel ; ne pas couper le réseau en production.
- Vérifier la saisie tactile/physique, brouillon et réponse, puis un envoi volontaire uniquement si souhaité et dans un chat autorisé. Aucun envoi de test automatique. Ne pas révoquer ou supprimer un jeton valide pour la recette ; autorisation et refresh sont testés hors réseau, leur comportement réel reste à observer.
- Régression : vérifier le tiroir/mixeur stéréo, routes persistantes, gestes, zoom, huit styles et thèmes, et absence de doublons. Conserver un journal expurgé ; si échec, arrêter v0.6.0 et relancer v0.5.17.6 depuis sa copie intacte, sans migration de données. Le protocole est identique.
## Recette ciblée v0.5.17.6

- Vérifier `cat VERSION`, `python3 scripts/test-qml.py components` : nouveau `StereoMeterRuntime` (canaux séparés, carte inversée, mono, indisponibilité, géométrie B), test popup et test cases tiroir v0.5.17.5 toujours présents. Aucun FAIL ni boucle. Puis démarrer Quickshell ; les tests QML isolés ne prouvent pas le runtime PipeWire.
- Studio → Réglages globaux → Apparence / Réglettes : huit styles, sept identifiants historiques préservés, B opt-in. Basculer entre styles à 70/Auto/150, tester huit thèmes, tiroir et page, volume, mute, réordre, swipe. Relancer et vérifier la persistance du style choisi.
- Hors diffusion à faible volume, utiliser une source stéréo de test déjà routée vers un bus existant : gauche seul, puis droite seule, puis deux niveaux différents ; vérifier visuellement L/R et extinction en muet. Aucun routage global ni bus créé. Sur MONO, une seule colonne M ; sur AUX0–3 / surround, tiret, pas de capture ni message d'incompatibilité. Aucun second moniteur par canal, pas de flux technique dans les pistes.
- Fermer le tiroir ou changer de page : arrêt des mesures non visibles ; rouvrir : reprise des crêtes. Désactiver l’option vumètre : aucun moniteur actif. Vérifier la lisibilité et l'absence de débordement à 70 px, le clavier et la sélection audio du tiroir. Ne pas modifier le graphe QPWGraph.
- Restaurer le style de départ ; si rollback v0.5.17.5, sauvegarder JSON : l'ancienne version ne connaît pas `soft-b` et le normalise vers Original. [Comparaison conceptuelle](images/architecture/30-mixeur-design-a-b.svg).

## Recette ciblée v0.5.17.5

- `cat VERSION` : 0.5.17.5. `python3 scripts/test-qml.py components` sans FAIL ; le test popup doit confirmer la largeur bornée et le clic réel. L'échec v0.5.17.4 à la ligne 83 n'a pas été reproduit ici ; si le nouveau test échoue, relever les valeurs largeur/zoom/fenêtre et ne pas supprimer l'assertion.
- Studio → Tiroir → pistes audio : tester à 75/100/125/150/200 %, sélection via la coche et le libellé, focus et espace au clavier, défilement, labels longs avec infobulle, cases désactivées en mode automatique. Les choix absents restent mémorisés ; tester tout sélectionner/désélectionner, ordre, persistance après relance. Les pistes du mixeur de page et les niveaux PipeWire ne changent pas.
- Vérifier le popup audio Studio à 150 %, puis aux autres zooms ; aucune régression Twitch, clavier ou gestes. Le nouveau dessin est conceptuel, pas une capture.


## Recette ciblée v0.5.17.4

- `cat VERSION` doit indiquer 0.5.17.4 ; `python3 scripts/test-qml.py components` sans FAIL ni boucle. La v0.5.17.3 a réussi 27 entrées, 2 SKIP audio et INI PASS sur Qt 6.12.1 ; cela ne valide pas les nouveaux composants. Les deux nouveaux tests vérifient l’effacement dans un vrai TextField et le popup au zoom 150 %.
- Twitch : choisir 👍, ❤️, 😂, 🔥 ou 👏. Le premier Backspace virtuel enlève l’espace final, le second enlève l’emoji entier sans « � ». Tester insertion au milieu du texte, sélection, accent combiné, emoji avec modificateur et séquence ZWJ ; comparer au clavier physique, qui n’est pas modifié. Kappa/LUL restent du texte éditable lettre par lettre. Pas d’envoi involontaire.
- Vérifier majuscules et 123/ABC actifs, stabilité de géométrie, fond 60 %, touches 88 % au repos, texte contrasté, clavier de 162 px logiques maximum ; les huit thèmes restent inchangés. Indicateur de page absent pendant ouverture, présent de nouveau selon préférence en fermant ; vérifier swipe, Overview et tiroir, absence d’interception par l’indicateur.
- Studio : menu audio à 75, 100, 125, 150 et 200 % ; options de 44 px avant zoom, même police que le champ, pleine largeur si espace fenêtre suffisant, défilement, coche active. Sélection au clic/tap, restauration après redémarrage, cible absente et refus d’écriture. Ne pas modifier le graphe PipeWire. Le nouveau dessin est une maquette, pas une preuve du rendu réel.



## Recette ciblée v0.5.17.3

Exécuter `python3 scripts/test-qml.py components` depuis le dossier de la version et vérifier `cat VERSION`. Aucun `Binding loop detected` pour DeckButton, aucune erreur du test VirtualKeyboardRuntime. Tester sur le XENEON EDGE : passage a → A → 123 → 1 → @ → ! → ABC → A, réaction Kappa, effacement et espace ; touches sans chevauchement aux différentes largeurs, ouverture/fermeture sans perte du brouillon, aucun envoi involontaire. Les deux SKIP audio sont attendus dans QA isolée. Les tests statiques et le rendu conceptuel ne prouvent pas le runtime.

Le retour Arch v0.5.12.1 confirme Python, lint et Qt Quick Test (aucun ResourceWarning ni binding loop dans le bilan filtré) ; gate 77. La v0.5.13 conserve les commandes de [validation Qt et démarrage isolé](qa/QML_VALIDATION.md) et extrait le service audio. Le démarrage v0.5.13 est confirmé par le journal utilisateur (`Configuration Loaded`) ; la recette audio complète reste à confirmer. La v0.5.13.1 corrige les avertissements QSettings et booléens Studio ; la disparition de ces avertissements doit être vérifiée sur le poste. Sway et Node.js sont facultatifs sur le poste, sans transformer un SKIP en PASS. Les scénarios détaillés historiques sont conservés dans [la recette v0.5.10](history/v0.5.10/docs/QA.md) : utiliser les scénarios utiles en tenant compte des évolutions ultérieures (quatre onglets, pas de flèches dans le tiroir Audio, chat interactif uniquement Twitch Favoris).

## Stratégie de validation

Voir [stratégie](qa/TEST_STRATEGY.md). Lancer `./scripts/test.sh` avant/après, et `./scripts/test-module.sh <module>` pour tout périmètre concerné. Les résultats effectivement exécutés sont dans [VALIDATION.txt](VALIDATION.txt).

## Recette minimale de chaque livraison sur Arch/Niri

Sauvegarder la configuration et arrêter l'ancienne instance. Aucun vrai message ni réautorisation OAuth sans action volontaire. Utiliser une page de test, ne pas modifier la configuration système.

| Domaine | Vérification | Critère |
|---|---|---|
| Démarrage | `EDGE_STUDIO_OPEN=1 ./launch.sh` | Dashboard et Studio sur les écrans attendus, pas d'erreur QML bloquante ; tray/IPC |
| Comptes | Ouvrir Twitch, afficher le dialogue de déconnexion si compte actif, choisir Non | Dialogue lisible et compte inchangé ; quatre onglets accessibles |
| Studio | Zoom 75/125/200 %, scroll, resize, saisie Entrée/Tab/Échap | Tabs fixes, pas de texte coupé, valeur stable et aperçus passifs |
| Store | Redémarrer avec layout existant, créer une page vide de test | IDs, ordre, thème et options conservés ; pas de preset imposé |
| Navigation | Swipe sous/au-delà du seuil, wrap, trois doigts, Overview | Axe et seuil respectés, pas de lecteur dupliqué |
| Twitch | Favoris, qualité, barre mobile/ancrée, menus, split, pan/pinch, masquage du chat | Lecture continue hors page ; timer suspendu en interaction, barre désactivée ne revient pas |
| Chat | Scroll, retour direct, brouillon, clavier, réponse | Pas d'envoi automatique ; identité affichée et contrôlée ; refus conserve brouillon |
| Audio | Volume, mute, réordre, sélection, largeur Auto/70/150, huit sabots | Page et tiroir indépendants pour l'ordre ; contrôles partagés ; horizontal dans tiroir sans flèches |
| Vumètres | MONO/FL-FR puis AUX/surround | Mesure réelle uniquement si compatible et visible, pas d'erreur de capture ; autres pistes contrôlables |
| Tiroir | Ouverture/fermeture, sélection vide, coque et contour | Aucun changement de page, de volume involontaire ou arrêt du live |
| Design | Huit thèmes, formes, opacité, icônes, réglettes | Palette Studio indépendante, aucun changement des gestes |
| MPRIS/vidéo | Contrôles externe et vidéo locale | Capacités respectées ; vidéo locale pause hors page |
| Monitoring | Valeurs absentes et presets | Une collecte partagée, pas de donnée inventée |

## Recette ciblée v0.5.13.1 — Studio

1. Exécuter `python3 scripts/test-qml.py components` : le test réel des préférences lit un INI préexistant dans un chemin isolé avec espace, #, % et accent, modifie les valeurs, recrée le composant ; le lanceur vérifie le contenu sur disque. Aucun accès aux réglages réels. Attendre `Studio INI: PASS (ecriture sur disque)`.
2. Sauvegarder `studio.ini` et `dashboard.json`, arrêter v0.5.13 et lancer v0.5.13.1. Vérifier l’absence des messages `Failed to initialize QSettings instance`, `application identifiers have not been set` et `StudioCanvasCatalog.qml` / `Unable to assign [undefined] to bool`.
3. Régler le zoom à 150 % et choisir un modificateur autre que Ctrl. Quitter proprement, relancer et vérifier les deux valeurs ; remettre les préférences souhaitées. Vérifier le fichier `studio.ini` (catégorie Studio), sans modifier le JSON pour cette recette.
4. Ouvrir les pages contenant widgets graphiques et non graphiques ; vérifier les aperçus et les gestes. La divergence de version Qt/Quickshell doit être traitée séparément ; aucune installation ni recompilation automatique.

## Recette ciblée audio v0.5.13 / v0.5.13.1 (avant v0.5.14)

1. Sur v0.5.12.1, noter les pistes visibles, ordre et sélection dans les pages et le tiroir ; sauvegarder les réglages. Arrêter cette instance.
2. Lancer v0.5.13.1 et comparer les pistes. Ouvrir Studio et le tiroir : mêmes pistes et clés de sélection, aucun doublon de moniteur, état partagé.
3. Modifier un volume et un mute depuis une page puis le tiroir : vérifier les deux vues et le son réel. Réordonner les pistes et vérifier les ordres indépendants et leur persistance après relance.
4. Démarrer/arrêter un lecteur local, tester la disparition/réapparition du flux ; si possible débrancher/rebrancher un périphérique non critique. Les pistes doivent suivre sans réinitialiser inutilement les autres faders.
5. Tester MONO/FL-FR puis AUX/multicanal si disponible ; absence de `PwNode is missing channels present in capture stream`, pistes incompatibles toujours contrôlables et sans vumètre. Vérifier l’ouverture/fermeture du tiroir, le swipe et l’Overview.
6. Noter les écarts et conserver le journal sans secrets. Ne pas redémarrer PipeWire ni interrompre un stream en production pour cette recette. En cas de régression, revenir à v0.5.12.1 selon [installation](INSTALLATION.md).

## Recette ciblée routage individuel et persistance v0.5.16

Avant la recette, `python3 scripts/test-qml.py components` : `test_binary_ids`, `test_instances_and_loss` et les tests de sélection réelle si le catalogue isolé est disponible. Les cas dépendant des sorties peuvent SKIP. Puis :

1. Arrêter la version précédente, sauvegarder les réglages, lancer v0.5.16. Hors diffusion, à faible volume, noter le défaut système et les liens `pw-link -l`. Vérifier l'absence de mutation du graphe externe.
2. Utiliser `audioOutputs`, copier les cibles `players[].target` et les IDs de sorties exacts. Affecter Twitch à « 🎬 Media » et une vidéo locale à une autre sortie existante, par exemple Music. Deux vidéos locales permettent aussi de vérifier deux instances du même rôle ; une commande `audioRoute video` doit alors être refusée. Pas de nouveau bus. Les deux flux doivent être vérifiés à l'écoute et dans QPWGraph sans routage imposé par un patchbay.
3. Changer une seule route pendant la lecture, puis la source Twitch ou le fichier vidéo. Noter toute interruption, vérifier l'autre route, volume/mute, gestes et défaut système. Vidéo pause hors page ; Twitch continue hors page. Le nom natif et la carte de canaux sont à relever, pas à supposer.
4. Tester ID inconnu, widget inconnu, réinitialisation d'une seule instance et suppression d'une vidéo de test : demandes des autres lecteurs inchangées. Réinitialiser le layout de test si nécessaire sans toucher aux pages existantes.
5. Hors diffusion, avec un son non sensible et une cible non critique, vérifier perte et reconnexion : `unavailable-muted`, `blocked:true`, silence demandé, même ID rétabli, mute volontaire conservé. Ne pas supprimer un bus pour le test ; ne pas déclarer la protection matérielle garantie. Revenir au défaut avec `audioReset` si la destination a changé d'ID.
6. Affecter deux widgets via l’inspecteur Sortie audio et relever le résultat IPC. Sauvegarder puis relancer EdgeDeck : les routes sont restaurées, schéma 1 inchangé. Vérifier le fichier JSON sauvegardé (sans le publier), le changement d’une route via IPC répercuté dans Studio, le retour au défaut et l’ID absent conservé. Tester sur une copie de configuration ; ne pas supprimer un bus pour simuler sa perte. Vérifier le mixeur, le tiroir, les vumètres et les préférences Studio. Voir [routage](AUDIO_ROUTING.md), [checklist de release](qa/REGRESSION_CHECKLIST.md).

### Documentation illustrée

Contrôler le rendu et les liens relatifs des images de la [galerie](images/architecture/README.md), les sources `.dot` et les références dans les documents normatifs. Les schémas reconstitués ne remplacent pas une capture de runtime ; les propositions abandonnées restent dans l’historique.

## Recette historique v0.5.17 (popup retiré en v0.5.17.2)

Les vérifications du popup ne s’appliquent plus à la version actuelle.

- Vérifier le bouton Lecteurs dans le mixeur et dans le tiroir Audio (largeur suffisante), le popup, le choix explicite de deux widgets, l’état d’un lecteur non monté et la fermeture du popup. Tester la navigation et les gestes du mixeur/tiroir après fermeture.
- Sur Twitch et une vidéo, modifier le volume Qt et le mute d’un seul widget ; vérifier l’autre lecteur, le volume de bus PipeWire, les vumètres et les routes dans Studio. Le volume Twitch doit être conservé via ses préférences historiques. Supprimer/recréer un widget de test et vérifier l’absence de commande obsolète. Vérifier la protection sans fuite audible hors diffusion.
- Vérifier que les fichiers SVG de la [galerie](images/architecture/README.md) sont lisibles hors ligne, cohérents avec les visuels du chat et leurs statuts. Maquettes statiques approximatives ; aucune promesse de fidélité pixel à pixel.
- Aucun nouveau null sink, aucune commande PipeWire externe, clés et ordre des pistes inchangés ; `pw-link -l` et écoute réelle sont nécessaires pour confirmer les flux. Ne pas attribuer un nœud générique `quickshell` à un wid par simple nom.

## Recette ciblée v0.5.17.1

- `python3 scripts/test-qml.py components` : `AudioRoutingRuntime`, notamment `test_registration_lifetime`, doit charger le vrai RoutedAudioOutput et vérifier l’enregistrement puis la destruction. Aucun `Non-existent attached object`. Lancer également le gate complet.
- Relancer l’application sur Arch avec la configuration existante : `Configuration Loaded`, puis recette courante ci-dessous (le popup est retiré). L’avertissement de compilation Qt/Quickshell est indépendant, pas corrigé ici.
- Les 23 SVG de la galerie doivent avoir un fond noir opaque, des libellés lisibles et des liens relatifs valides. La géométrie et les statuts historiques sont conservés ; aucune modification des thèmes du dashboard.

## Recette ciblée v0.5.17.2

1. `python3 scripts/test-qml.py components` : `ChatComposerBarRuntime` et `VirtualKeyboardRuntime` doivent passer (composants réels, contrôleur fictif, aucun envoi), ainsi que `StudioAudioRouteRuntime`, `AudioRoutingRuntime` et le test INI. Puis `./scripts/test-release.sh`. Vérifier le chargement complet `Configuration Loaded` sur Arch.
2. Mixeur et tiroir : pas de bouton Lecteurs ni de popup, hauteur et en-tête d’origine ; faders, ordre, mute, vumètres et navigation inchangés. Studio : destination du widget via sélecteur habillé, texte/indicateur/choix lisibles, route sauvegardée et persistante. Vérifier QPWGraph sans nouveau sink ni lien externe imposé.
3. Twitch Favoris : champ en pied du chat, identité correcte, clavier ouvert sur tap ou bouton, ancré au bas de la vidéo sur sa largeur et semi-transparent (fond uniquement) ; la vidéo ne se redimensionne pas. Tester split étroit/large, zoom, immersion, les huit thèmes et la barre flottante/ancrée. Le chat reste défilable hors du champ. Vérifier swipe hors clavier, pan/pinch, trois doigts Overview, tiroir et gestes globaux ; aucune activation vidéo par une touche.
4. AZERTY, majuscules, chiffres/symboles, accents, espace, effacement et sélection avec clavier physique ; emoji/emotes et annulation de réponse. Envoyer seulement volontairement sur un canal de test : 500 caractères maximum, vide refusé, pas de doublon, succès efface et refus conserve. Les tests isolés ne réalisent aucun envoi.
5. Masquer via bouton ou Échap : brouillon conservé ; changement de page, Overview et chat masqué ferment le clavier. Revenir au même compte/canal conserve le brouillon ; changement de chaîne ou révision de compte l’efface. Aucun accès écriture si OAuth lecture seule. Pas de nouvelle autorisation automatique.
6. Vérifier les trois nouvelles illustrations sur fond noir, les liens relatifs et la distinction maquette / schéma / historique. Ne pas présenter ces visuels comme une capture QML.

Retour arrière : arrêter EdgeDeck puis relancer v0.5.17.1 (même JSON schéma 1, sauvegarde préalable recommandée).

## Recette alpha.2 — à exécuter sur environnement compatible

1. Sur une copie des réglages et hors diffusion, exécuter `python3 scripts/test-qml.py lint`, `python3 scripts/test-qml.py components`, puis `./scripts/test-release.sh`. Relever PASS/FAIL/SKIP et INI ; aucun SKIP assimilé à PASS. La dérogation smoke alpha.1 ne vaut pas pour alpha.2.
2. Vérifier que le compte chat existant reste utilisable sans nouvel OAuth ; compléter les autorisations depuis Studio → Comptes, vérifier lecture/écriture chat et lecture des suivis. Aucun secret à transmettre.
3. Avec deux instances Twitch et un lecteur actif, déclencher un import depuis les réglages Twitch ; vérifier la liste partagée, l’absence de lecture automatique et la continuité lecteur/chat. Avec plus de 100 suivis si possible, vérifier la dernière page et les profils. Relancer l’import : aucun doublon, groupes/ordre conservés, favoris non suivis conservés.
4. Retirer un favori suivi, réimporter : il reste exclu, y compris après redémarrage. Le rajouter manuellement puis réimporter : une seule entrée. Vérifier le lecteur actif inchangé à la suppression. Aucun désabonnement Twitch.
5. Simuler une erreur réseau sur une copie de configuration, vérifier absence de modification partielle, message d’erreur et reprise manuelle. Tests Python couvrent aussi erreurs de page ultérieure, conflit, jeton inadéquat et erreur d’écriture.
6. Consigner les résultats et clôturer uniquement après qualification requise ou dérogation explicite applicable.

## Lot 3 — découverte M01

Exécuter `python3 core/plugin_registry.py` puis `./scripts/test-module.sh core`. Sur le dépôt sans extension, attendre le code 0 et les deux collections vides. Les [cas isolés](../tests/test_plugin_registry.py) vérifient les manifestes, collisions natives et croisées, chemins, dépendances, permutations et codes 0/1/2. Vérifier la parité des kinds avec le catalogue JS si sa structure change. Voir [contrat API 1](../plugins/README.md). Le gate global reste distinct.

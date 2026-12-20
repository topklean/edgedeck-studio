# Recette active — référence v0.6.9

Les scénarios restent des critères de non-régression, pas des PASS. R01–R10 acceptés globalement au lot 1 (gate 77, dérogation expirée) ; voir [état](../DEV_STATE.md) et [preuves](VALIDATION.txt). Les [critères M01–M06](contracts/modular-boundaries.md#validation) complètent les recettes.

La [recette intégrale avant consolidation](history/modularisation-0.6.9/docs/QA.md) conserve les procédures historiques et détaillées : les renvois ci-dessous sont **toujours applicables lorsque le périmètre est affecté**. Ne pas traiter une recette archivée comme obsolète par défaut.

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

Les recettes détaillées des lots 4–14 sont indexées ci-dessous, pas remplacées. Reporter les résultats dans DEV_STATE et VALIDATION, séparément par environnement. La fermeture exige le gate strict 0 sur une base compatible, les contrôles complémentaires et les preuves réelles des contrats/pilotes/coexistence ; un simple accord global, les anciens PASS et les doubles ne suffisent pas. Une limite de contrat non levée doit être explicitée et résolue ou faire l'objet d'une décision de périmètre, pas masquée dans le guide. Toute correction doit rester ciblée, avec régression et gate final ; aucun refactoring QML avant gate préalable 0.

La reprise ciblée est activée à la clôture du lot 15, explicitement et de façon synchronisée dans AGENTS, le guide et DEV_STATE. Ne pas étendre le contrat M01/M02 implicitement ; la qualification acceptée porte sur les capacités réellement disponibles, pas sur une API audio générique. Aucun adaptateur ni publication stable ; le lot 16 est depuis clôturé séparément (voir DEV_STATE). Retour arrière : maintenir main ou revert du lot de qualification, sans migration ; les copies de recette restent séparées.

## Lot 14 — validation du parallèle

[Recette détaillée et critères de non-régression](history/modularisation-0.6.9/docs/QA.md#lot-14--validation-du-parallèle). Voir la matrice du lot 15 ; validation antérieure globale, pas de nouveau PASS individuel.

## Devices — reconnaissance et aperçu de rotation

PR #19 close sur accord du mainteneur le 2026-12-20 (VERSION 0.6.9, gate 77, test natif/Lab/M04/lint/composants/INI PASS sur machine cible, recette matérielle XENEON EDGE acceptée globalement sans détail individuel transmis ; voir [DEV_STATE](../DEV_STATE.md)). Les scénarios ci-dessous demeurent les références de non-régression, pas des PASS individuels. Les réglages affichage/VCP sont réels sur demande explicite. Avant recette, disposer d'un écran Studio distinct, sauvegarder les réglages système/écran et le dashboard, savoir restaurer une orientation/mode depuis le compositeur. Aucun test automatisé ne doit écrire sur le matériel réel.

1. Démarrer l'application avec Studio fermé ; vérifier un seul scan de lecture de durée de vie shell, sans ouvrir Devices. Ouvrir Devices : instantané déjà disponible ou progression, bouton manuel. Changer d'onglet/masquer : pas de nouveau scan dû à la vue ; hotplug réel ou doubles : identité réévaluée, aucun polling, aucune écriture automatique. Dans le Lab, service passif sans scan ni écriture. Vérifier que `tst_DevicesView` et `tst_PilotCoexistence` compilent en QtTest sans importer Quickshell et que le lint ne signale aucun ID dupliqué. Rejouer `python3 scripts/test-devices-runtime.py` (même URI canonique et même QObject côté shell et Loader M03 ; Lab passif sans appel Python ; mode actif avec double strict : scan initial avant chargement de la vue, bouton réellement activé et signal de clic, résultat renouvelé, aucun scan à la réouverture ; exactement deux appels de lecture et aucune écriture), test-plugin, Lab, Core/Studio/Design, test-contracts, gate strict. Vérifier que le clic manuel produit bien l’état de lecture et que le journal ne contient ni « DeviceRuntime is not a function » ni erreurs de bindings.
2. Comparer les sources Qt, DRM/EDID/DDC/CI et le backend choisi (Niri, wlr-randr, Hyprland, KScreen, XRandR) ; GNOME Wayland et sessions inconnues repli. Vérifier fabricant déclaré, série expurgée et provenance, résolution/fréquence, échelle, coordonnées, bus et codes VCP. Doubles : absence/doublon/conflit/alias sûr, outils/permissions indisponibles. Aucun rapprochement sur géométrie. Vérifier grille adaptative, texte et contraste thèmes/zoom, boutons >=44 px (dont les trois associations après perte/retour et stabilisation du layout), focus et scroll, quatre sections.
3. Sur cible Edge unique et série certaine, rotation 0°, +90°, -90°, +180°, -180° : cliquer une seule fois, vérifier le changement réel et la relecture, confirmer 20 s pour conserver ; tester annulation et expiration depuis Studio distinct, vérifier restauration et état relu. Sans backend d'écriture ou identité/capacité vérifiée, bouton désactivé. Pas d'orientation fictive. Vérifier que les autres sorties ne reçoivent pas de commande et qu'aucune édition de configuration Niri n'est effectuée. Les associations historiques de test, INI et JSON demeurent inchangés.
4. Même scénario pour mode/résolution, échelle, VRR uniquement si supporté, VCP déclaré avec valeur/plage/choix vérifiés. Sliders : aucune écriture sur mouvement, bouton Appliquer nécessaire ; retour d'état réel avant confirmation. Entrée vidéo 0x60 en lecture seule. Débrancher dans des doubles pendant transaction : refus de restaurer un autre écran ; échec/retour non vérifié visible, pas d'annonce de succès fictif. Retour automatique best-effort, notamment arrêt brutal/perte du lien ; restaurer manuellement si nécessaire. Les paramètres système/moniteur peuvent persister indépendamment de Studio.
5. Tests isolés `python3 -m unittest discover -s tests -p 'test_device*.py'` et `node tests/test_devices.js` : fixtures, commandes exactes, série, confirmation/annulation, refus, aucun accès matériel. Relever SHA, gate 0 attendu sur poste compatible et recettes réelles séparées ; rester en brouillon si incomplet. Les backends Hyprland/GNOME permettent lecture et DDC/CI, pas de commande de mode/rotation dédiée dans ce candidat. X11 probe ne qualifie pas Quickshell X11.

## Lot 13 — qualification du pilote Devices

[Recette détaillée et critères de non-régression](history/modularisation-0.6.9/docs/QA.md#lot-13--qualification-du-pilote-devices). Voir la matrice du lot 15 ; validation antérieure globale, pas de nouveau PASS individuel.

## Lot 12 — recette du pilote Waveform à rejouer

[Recette détaillée et critères de non-régression](history/modularisation-0.6.9/docs/QA.md#lot-12--recette-du-pilote-waveform-à-rejouer). Voir la matrice du lot 15 ; validation antérieure globale, pas de nouveau PASS individuel.

## Autres recettes ciblées

| Périmètre | Procédure complète |
|---|---|
| M01 registre | [Lot 3](history/modularisation-0.6.9/docs/QA.md#lot-3--découverte-m01) |
| M02 Deck | [Lot 4](history/modularisation-0.6.9/docs/QA.md#lot-4--complément-m02-à-exécuter) |
| M03 Studio | [Lot 5](history/modularisation-0.6.9/docs/QA.md#lot-5--m03-à-rejouer-après-clôture-sous-dérogation) |
| M04 store | [Lot 6](history/modularisation-0.6.9/docs/QA.md#lot-6--m04-à-rejouer-après-clôture-sous-dérogation) |
| M05 services | [Lot 7](history/modularisation-0.6.9/docs/QA.md#lot-7--m05-à-rejouer-après-clôture-sous-dérogation) |
| M06 écran | [Lot 8](history/modularisation-0.6.9/docs/QA.md#lot-8--deck-et-écran-natif-à-rejouer-après-clôture-sous-dérogation) |
| Lab | [Lot 9](history/modularisation-0.6.9/docs/QA.md#lot-9--lab-à-rejouer-après-clôture-sous-dérogation) |
| Commandes extensions | [Lot 10](history/modularisation-0.6.9/docs/QA.md#lot-10--commandes-des-extensions-à-rejouer-après-clôture-sous-dérogation) |
| Documentation | [Lot 11](history/modularisation-0.6.9/docs/QA.md#lot-11--qualification-documentaire-avant-fusion) |
| Twitch import et widget | [Alpha.2](history/modularisation-0.6.9/docs/QA.md#recette-alpha2--à-exécuter-sur-environnement-compatible), [0.6.8](history/modularisation-0.6.9/docs/QA.md#v068--widget-dédié-historique-qualification-globale-utilisateur-acquise) |
| Audio, Studio, chat, navigation | [Index intégral des recettes](history/modularisation-0.6.9/docs/QA.md) ; sélectionner les scénarios utiles selon l'implémentation actuelle. |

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

## Recette ciblée v0.6.0

[Recette historique](history/modularisation-0.6.9/docs/QA.md#recette-ciblée-v060).

## Recette ciblée v0.5.17.2

[Recette historique](history/modularisation-0.6.9/docs/QA.md#recette-ciblée-v05172).

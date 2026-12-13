# Recette EdgeDeck Studio

## Démarrage et dialogue de déconnexion (v0.5.10)

1. Arrêter l’ancienne instance et lancer la v0.5.10 avec Studio ouvert. Vérifier l’absence de l’erreur `Invalid property assignment: "implicitWidth" is a read-only property` et le chargement des quatre onglets.
2. Si un compte est connecté, ouvrir Comptes → Twitch → Déconnecter localement ; vérifier le texte entier, le retour à la ligne et les deux boutons aux zooms 75/125/200 %. Choisir Non : le compte doit rester inchangé. Ne confirmer Oui que si une déconnexion réelle est souhaitée.
3. Vérifier le retour au tableau de bord, sans changement du lecteur, du mixeur ou des gestes. Le correctif ne nécessite aucune migration. En cas de problème, conserver les sources v0.5.9 intactes (cette version présente toutefois l’erreur de démarrage signalée) ou revenir à la dernière version fonctionnelle sur le poste.

## Comptes (v0.5.9)

1. Ouvrir Comptes → Twitch avec le jeton existant ; vérifier le pseudo, les droits lecture/écriture, Actualiser et l’affichage du pseudo dans le composeur. Tester les quatre onglets à 75/125/200 %, zoom et scroll.
2. Avec un jeton lecture seule, vérifier que les messages restent reçus et que l’envoi est désactivé. Choisir Autoriser l’écriture, ouvrir Twitch avec le compte voulu, saisir le code et accepter. Aucun jeton ni secret affiché.
3. Vérifier la pause des deux chats pendant l’autorisation, la continuité de la vidéo, puis la reprise avec le nouveau pseudo. Annuler une autorisation avant validation : l’ancien compte doit rester disponible. Tester la réautorisation refusée, hors réseau et le code expiré.
4. Changer de compte avec un brouillon ouvert : le composeur se ferme et le brouillon est effacé. Un envoi en cours peut se terminer avant le changement ; aucun nouvel envoi ne doit partir pendant le changement. Envoyer un message de test explicitement et vérifier l’expéditeur.
5. Déconnecter localement après confirmation ; le jeton chat disparaît, le lecteur et twitch.json restent intacts. Reconnecter ensuite. Pour révoquer à distance, utiliser les paramètres Twitch. YouTube/OBS/autres sont informatifs, sans connexion.
6. Si l’application Twitch n’a jamais été configurée, effectuer la configuration initiale via `python3 backend/configure_twitch.py`. Retour arrière : relancer uniquement v0.5.8 ; le format de jeton est compatible, mais un compte changé/déconnecté reste changé/déconnecté.

## Chat interactif (v0.5.8, historique)

1. Avec l’ancien jeton, vérifier la lecture ; l’envoi doit être refusé avec instruction de réautorisation. Arrêter EdgeDeck, lancer `python3 backend/chat.py authorize --write`, valider sur Twitch puis relancer. Ne jamais transmettre les jetons.
2. Ouvrir Twitch Favoris, choisir une chaîne de test autorisée, toucher Écrire un message. Vérifier le clavier tactile AZERTY, majuscules, symboles, sélection, effacement et clavier physique. Envoyer un message explicitement et contrôler l’apparition via EventSub (sans doublon).
3. Appui long ou clic droit sur un message : Répondre, Réagir, Copier. Vérifier que la réponse Twitch est liée au message d’origine ; la réaction insère seulement du texte à confirmer. Tester l’annulation de réponse, les liens, le scroll vertical, swipe horizontal et reprise du direct.
4. Tester un message refusé ou limite de débit, vérifier le brouillon intact et aucune répétition automatique. Changer de chaîne, vérifier le brouillon et le parent effacés ; un résultat ancien ne doit pas modifier le nouveau chat. Quitter la page / Overview / masquer le chat : fermeture du composeur. Tester les deux sources de chat (chaîne propre et favorite).
5. Vérifier les tailles du popup et des touches sur le XENEON EDGE. Les tests hors interface ne couvrent pas le rendu, la saisie Wayland ni les droits OAuth réels. Repli : relancer v0.5.7 seule ; le jeton lecture+écriture demeure compatible, réautoriser en lecture seule si souhaité.

## Barre au bord, aperçu et visibilité Twitch (v0.5.7)

1. Sur la page Twitch, ancrer la barre au-dessus du chat : son fond commence au bord du widget (Y=0), les boutons conservent leur padding, le chat commence après la barre. Tester le split, mode immersion, widget plus petit/décalé et chat caché. Hors ancrage, la position minimale reste protégée.
2. Taper sur chaque bouton de la barre ancrée, notamment leur partie haute, puis tester le tiroir et le swipe depuis la bande supérieure hors barre et les 3 px supérieurs. Vérifier le bouton Overview (décalé si nécessaire) et le geste trois doigts. Tester le déplacement de la barre, le passage de la bande globale et la restauration après désancrage ; contrôler les autres pages.
3. Barre flottante expirée, changer le contour, le thème, la latence et l’opacité depuis Studio : elle doit réapparaître sans recharger le flux. Maintenir le curseur d’opacité plus de 1,5 s, puis relâcher : aperçu réel en direct, délai réarmé, sauvegarde unique au relâchement. Vérifier la fermeture de Studio ou le changement de sélection pendant le réglage.
4. Désactiver Afficher la barre flottante : fermer les menus, libérer la hauteur du chat, vérifier que les taps et changements de réglage ne la réaffichent pas. Réactiver ou réinitialiser : réapparition, ancrage conservé. Vérifier le redémarrage avec la préférence désactivée, la lecture et le son inchangés.
5. Repli : arrêter v0.5.7 et relancer v0.5.6 seule ; sauvegarder la configuration avant retour. La nouvelle préférence est ignorée par v0.5.6.

## Réglages locaux Twitch et fermeture extérieure (v0.5.6)

1. Sauvegarder dashboard.json de v0.5.5 (contour global désactivé si possible), arrêter cette version et lancer v0.5.6 seule. Dans Studio, choisir Twitch Favoris dans Pages et widgets : vérifier que le contour est repris et que Réglages globaux → Boutons ne contient plus l’option.
2. Dans Twitch View — Barre flottante, tester 0, 25, 50, 90 et 100 % : seul le fond change, l’aperçu suit le curseur, le widget réel reçoit la valeur au relâchement. Tester les flèches clavier, le contour, le reset local (true / 90), la sauvegarde et le redémarrage. Vérifier les thèmes, les deux modes de barre et l’absence d’effet sur les autres widgets.
3. Ouvrir « … », taper dans le chat, la vidéo, le splitter et sur un autre bouton de la barre : le premier tap ferme le menu sans action sous-jacente. Réouvrir, utiliser les contrôles du menu, le menu qualité, les favoris en mode compact. Vérifier qu’aucune couche invisible ne reste après fermeture. Vérifier aussi les gestes globaux prioritaires et l’Overview.
4. Hors ancrage, attendre 1,5 s + fondu après fermeture ; en ancrage, la barre doit rester affichée. Tester changement de page, chat étroit, redimensionnement et déplacement ; ne pas relancer le lecteur.
5. Retour arrière : conserver la sauvegarde v0.5.5 ; v0.5.5 ignore les propriétés locales et peut les perdre lors d’une sauvegarde.

## Barre ancrée compacte et contour (v0.5.5)

1. Arrêter v0.5.4, sauvegarder la configuration et lancer v0.5.5 seule. Ancrer en haut du chat avec la bande globale de 18 px : vérifier la remontée de la barre (Y 14 px à taille normale), le titre plus proche et les commandes entièrement sous la bande. Tester les gestes globaux, le grip, le split, un chat étroit, l’immersion et un widget situé sous la bande.
2. Studio → Réglages globaux → Boutons : désactiver le contour, vérifier l’aperçu et le widget réel en modes flottant et ancré. Le fond et les six boutons restent identiques. Redémarrer : le choix doit être conservé ; le reset des boutons réactive le contour.
3. Désancrer la barre et vérifier le masquage après 1500 ms + 180 ms, la réapparition au toucher et les menus. Le lecteur ne doit pas être redémarré.


## Ancrage Twitch (v0.5.3)

1. Arrêter v0.5.2 puis lancer v0.5.3 seule. Avec chat affiché, glisser la poignée au-dessus du chat et relâcher : alignement en haut, points accentués, barre visible après 5 s et après tap vidéo. Vérifier que les messages restent sous la barre.
2. Déplacer sur la vidéo ou au milieu du chat : points atténués, disparition après 1500 ms + 180 ms hors interaction. Vérifier les menus, le volume, le swipe et le tap vidéo.
3. Ancrer à nouveau, changer le split, réduire le chat, basculer immersion : barre bornée et alignée. Masquer le chat : disparition après le délai ; révéler par tap vidéo puis réafficher le chat : ancrage rétabli. Déplacer pendant chat masqué puis réafficher : pas de restauration de l’ancien ancrage.
4. Overview et changement de page masquent toujours la barre ; retour sur la page avec chat visible et ancrage conservé. Annuler un déplacement via Overview : aucun nouvel ancrage. Vérifier la réinitialisation de la position au redémarrage.

## Barre Twitch mobile (v0.5.2 — hors ancrage)

1. Arrêter v0.5.1, lancer v0.5.2 seule. Avec chat affiché puis caché, attendre au moins 2 s sans interaction : la barre doit être invisible (1500 ms + fondu 180 ms), et un tap sur la vidéo doit la réafficher même en arrêt ou chargement.
2. Saisir la poignée à six points au doigt ; déplacer vers les quatre coins, vérifier le clamp sous la bande globale, le suivi sans saut, l’absence de clic sur les commandes et de pan/swipe involontaire. Attendre 2 s après relâchement ; réafficher et vérifier la position. Changer de page, revenir et répéter avec widget mis à l’échelle.
3. En haut puis en bas, ouvrir les favoris et les réglages : menus accessibles sous/au-dessus de la barre selon la place ; défilement et actions intactes, pas de masquage pendant un menu ouvert. Fermer au tap vidéo, attendre 2 s. Répéter après volume, split, pinch et interruption par Overview trois doigts.
4. Vérifier qu’aucune zone invisible n’intercepte les gestes vidéo, que le chat ne réserve pas de grande zone vide quand la barre est en bas ou masquée, et que le stream reste continu. La position revient au centrage historique au redémarrage.

## Compatibilité des vumètres (v0.5.1)

1. Arrêter la v0.5.0 et démarrer uniquement la v0.5.1 après sauvegarde. Identifier la piste AUX via `wpctl status` puis `wpctl inspect ID` et `pw-cli enum-params ID Props`. Ne pas modifier le routage.
2. Ouvrir le widget Audio et le tiroir : la piste AUX0–AUX3 doit rester visible et réglable, avec un tiret à la place des LED. Vérifier également les cartes inconnues et surround ; aucun flux de mesure ne doit être créé pour ces pistes.
3. Jouer du son sur une piste MONO ou FL/FR : vérifier que les LED bougent, puis le silence et le mute. Déconnecter/reconnecter une piste et vérifier la réévaluation.
4. Vérifier le journal : absence de répétition de `missing channels present in capture stream` pour la piste AUX. Si une piste standard déclenche encore une erreur, relever sa carte de canaux et désactiver temporairement les vumètres dans Réglages globaux → Audio et réglettes.
5. Vérifier largeur, ordre, swipe, volume et mute inchangés. Aucun changement de configuration PipeWire ou WirePlumber requis.

## Studio Minimal (v0.5.0) — recette sur poste Arch

1. Arrêter la v0.4.11, sauvegarder `dashboard.json` et `studio.ini`, démarrer la v0.5.0 depuis son dossier. Vérifier l’absence d’erreur QML dans le journal. Ne pas lancer deux instances.
2. Vérifier les trois onglets à 1400 × 850, en maximisé puis avec la fenêtre réduite ; tester 75, 100, 125, 150 et 200 %, molette sans modificateur et avec le raccourci configuré. Le scroll se fait dans le panneau actif ; les tabs restent visibles. Tester les séparateurs et les zones minimales.
3. Pages et widgets : créer, renommer, déplacer et supprimer une page, ajouter le preset Monitoring, filtrer le catalogue, déplacer/redimensionner un widget, tester les saisies numériques (Entrée/Tab/Échap), les sections repliables et les dialogues de suppression/récupération. Vérifier les aperçus Monitoring et MPRIS ; aucune commande de lecture depuis un aperçu.
4. Réglages globaux : parcourir les huit catégories, changer chacun des huit thèmes (Studio reste graphite, les aperçus et le dashboard changent), tester les sept sabots, le curseur de largeur, les vumètres simulés, le mute local. Vérifier le retour Auto, les resets par famille et le reset global (uniquement sur une configuration de test). Tester les raccourcis clavier.
5. Tiroir : choisir Audio, une autre source puis Désactivé ; cocher/décocher les pistes, vérifier ordre, pistes absentes, zéro piste et débordement horizontal. Tester le contour et le rayon 0/14/40/80 px ; comparer la prévisualisation à la coque réelle. L’aperçu audio est fictif, les noms/ordre sont réels ; les autres sources sont schématiques.
6. Après sauvegarde et redémarrage, vérifier les pages, les réglages et le dashboard physique. Réexécuter la recette audio/tiroir précédente, notamment gestes, mute, réordonnancement, vumètres et absence de nouveaux flux depuis Studio.

## Vumètres audio (v0.4.11)

- Dans un widget Audio puis dans le tiroir, jouer un son sur une seule application à la fois : la piste correspondante doit réagir, ainsi que sa sortie si elle reçoit le son. Mettre en pause : tous les segments de la piste s'éteignent. Le pourcentage de volume reste indépendant.
- Couper/rétablir le son, déplacer le fader, réordonner les pistes, défiler vers les pistes cachées, fermer le tiroir et changer de page. Vérifier la libération des moniteurs hors écran, en muet et après fermeture. Vérifier qu'aucune piste « Quickshell Peak Detect » supplémentaire n'apparaît ni dans le mixeur ni dans Studio, et que la liste ne clignote pas.
- Tester aussi les entrées et les périphériques virtuels (Easy Effects notamment) : la mesure ouvre un flux natif temporaire, sans stockage des échantillons. Vérifier l'absence de changement de routage, d'erreurs PipeWire et de charge excessive. En cas d'anomalie désactiver les vumètres dans Studio → Réglages globaux → Apparence → Réglettes et relever le journal.
- Tester la désactivation, le redémarrage, la largeur minimale de 70 px et les sept sabots. Aucun empiètement sur la zone du fader. Les tests Node ne valident pas ces points matériels.

## Recette v0.4.7 — poste réel

- Ouvrir le tiroir Audio avec assez de sorties/applications pour dépasser la largeur visible. Vérifier la hauteur accrue, l’absence de flèches et la course plus longue ; comparer à un widget Audio de page qui conserve ses dimensions et ses flèches.
- Glisser horizontalement sur le nom d’une piste, le fond, puis directement sur un sabot ; atteindre la première et la dernière piste, inverser le sens et vérifier les limites. Aucun changement de volume, de page ni mute involontaire. Tester aussi le glissement sur un bouton Son/Muet et le retrait d’une piste pendant le scroll.
- Régler verticalement et en diagonale après verrouillage d’axe, tester tap, 0/50/100 %, clavier, mute, puis fermer via poignée, ×, extérieur et Overview. Tester les sept modèles et le raccord supérieur avec et sans contour. Si toutes les pistes tiennent, le swipe horizontal ne doit ni déplacer le contenu ni changer le volume. Confirmer sur le matériel, pas seulement avec Node.

## Recette v0.4.6 — poste réel

- Choisir chacun des sept modèles dans Studio, vérifier l’aperçu puis le mixeur de page et du tiroir, après sauvegarde et redémarrage.
- Vérifier les trois faces verticales et leurs onze graduations, repère au centre exact de la piste ; changer de thème (Precision suit l’accent), vérifier les modèles historiques et les réglages de couleur/forme précédents.
- Tester volume 0/50/100 %, glissement vertical, tap, clavier, mute, swipe horizontal et espace compact. Aucune poignée ne doit déborder ni bloquer les gestes du tiroir.

## Recette v0.4.5 — à exécuter sur le poste réel

1. Tiroir : activer le raccord et tester 0, 14, 40 et 80 px avec/sans contour, puis désactiver/réactiver et relancer. Vérifier aperçu pendant glissement, valeur persistante, bouton 14 px, marges et fermeture.
2. Apparence → Réglettes : choisir chaque poignée dans les aperçus, tester mixeur page et tiroir, huit palettes, formes et teintes, volume 0/50/100 %, mute et gestes. Vérifier réinitialisation et relance. La taille des poignées et la course ne changent pas.

## Recette v0.4.4 — à exécuter sur le poste réel

Dans Studio → Tiroir → Forme de la coque, tester les quatre combinaisons raccord/contour, sur thème clair puis sombre. Vérifier aperçu et tiroir réel, fond et coins identiques sans liseré, réaffichage immédiat, sauvegarde après relance, anciennes configurations (contour visible), reset global, fermeture et faders.

## Recette v0.4.3 — à exécuter sur le poste réel

1. Lancer v0.4.3 sur une copie sauvegardée de `dashboard.json` v0.4.2 ; vérifier rendu Original, huit palettes, boutons et gestes, absence d’erreurs QML et persistance après relance.
2. Studio → Réglages globaux → Apparence : varier forme/surface/opacité des widgets de page (0/50/100 %), contrôler que seul le fond devient transparent, textes lisibles ; monitoring local puis héritage global puis retour local (rayon, couleur, bordure conservés).
3. Twitch Favoris : taille 75/100/125 %, teintes et traits Original/Fin/Épais en EdgeDeck Original puis Arctic Light ; tester chevron, lecture, zoom, chat, focus, maintien du live. MPRIS : pictogramme avec/sans pochette, couleur sur pochette toujours blanche ; avatars/emotes intacts.
4. Audio en page puis tiroir : changer forme, piste 4/7/12 px et teinte poignée ; tap, drag haut/bas, swipe horizontal, mute et flèches. Curseur au niveau 0/50/100 % et course cohérente ; pas de commande involontaire. Tester aussi barres simples.
5. Studio → Tiroir : basculer le raccord supérieur ; contrôler y=0 avec épaules concaves, y=4 en mode historique, double liseré et bords bas arrondis. Ouvrir à 0/100/200 % d’animation, suivre le doigt, fermer depuis poignée, croix, extérieur, Échap, Overview. Choisir Audio puis widget compatible non Audio ; désactiver/réactiver et relancer. Aucun contour ajouté autour du widget embarqué.
6. Studio : zoom 75/125/200 %, scroll jusqu’au dernier contrôle, tab fixe, reset dédié et reset global ; aucun débordement bloquant. Tester écran tactile 2560 × 720 et écran de gestion.


## Tests automatisés

Depuis la racine, `./scripts/test.sh`. Nécessite Python 3, Node.js et les dépendances Python des tests. Arrêt au premier échec. La commande exécute les tests Python et tous les scripts `tests/test_*.js`, puis vérifie la syntaxe shell, le parsing AST Python, les JSON backend et les SVG. Les tests existants sont conservés sans réécriture en 0.3.1 ; les tests favoris couvrent les statuts Helix simulés, les erreurs et les raccordements QML statiques. En 0.3.2, le cas curseur + réponse filtrée mixte a été reproduit en échec avant correction ; l’ancien cas qui assimilait à tort un curseur à une réponse invalide a été remplacé par un corps réellement invalide. En 0.3.3, un test statique vérifie que les lignes du menu sont plus petites que le sélecteur, que les avatars tiennent dans le padding et que sélection et grisé restent raccordés. En 0.3.4, `test_video_pan.js` vérifie la géométrie de recadrage, les limites, les fonctions réelles du geste QML avec mocks et les raccordements statiques. En 0.3.5, `test_video_pinch.js` vérifie les facteurs de zoom, l’ancrage focal, les limites, le retour à l’image entière, les fonctions QML de changement de mode et l’annulation du swipe simulées ; le test de glissement v0.3.4 reste actif, avec l’assertion statique de reset adaptée au garde. En 0.3.6, `test_favorites_view.js` vérifie le tri stable, le retour à l’ordre initial sur erreur globale, la sélection par login, la géométrie vidéo/chat avec split et zoom, la bascule et les raccordements. En 0.3.7, `test_favorites_toolbar.js` vérifie les conditions d’automasquage, les menus, les taps/gestes annulés, les ressources et le câblage. Les tests v0.3.1/v0.3.4/v0.3.6 conservent leurs vérifications fonctionnelles et adaptent les raccordements statiques/harnais aux contrôles déplacés. En 0.3.8 tiroir, `test_widget_drawer.js` vérifie le choix du widget, la migration compatible, les limites, les fonctions réelles du geste QML simulées et les raccordements ; les contrats globaux et Overview incluent le nouveau réglage/garde. En 0.3.9, `test_drawer_coque.js` vérifie le caractère opt-in des contours, l’absence de gestionnaire d’entrée dans le décor et les raccordements statiques du tiroir et de l’Audio. En 0.3.10, `test_drawer_qml_syntax.js` détecte le séparateur invalide après le groupe `anchors` de l’en-tête, avec fixture négative et vérification des valeurs conservées. Ce contrôle ciblé ne remplace pas qmllint. En 0.3.11, `test_drawer_clean.js` vérifie les titres, le mode sans cadre limité au tiroir, la rangée de flèches, les trois panneaux de Studio et la sélection sauvegardée ; les tests de coque, réglages globaux, tiroir et géométrie des tabs sont adaptés aux changements demandés. Pour les résultats exacts de livraison, lire `VALIDATION.txt`.

Les tests JavaScript utilisent Node/vm et parfois des corps de fonctions extraits du QML avec mocks. Ils ne sont ni un compilateur QML ni des tests de rendu. Certains tests Python utilisent des fixtures, d'autres ouvrent un serveur HTTP local de test. Aucun test ne doit nécessiter de vrai jeton Twitch ni de compte utilisateur.

Si disponible, utiliser le qmllint de la version Qt installée, avec les chemins d'import Quickshell adaptés. Un test de syntaxe seul ne remplace pas un lancement avec le compositeur. Examiner les logs au démarrage (erreurs QML, avertissements Qt, ressources manquantes). Ne pas transmettre de secrets, URL HLS signées ou configurations privées.


### v0.4.2 : personnalisation des boutons

- Sauvegarder la configuration, démarrer dans un dossier séparé ; ancienne configuration sans clés de design : Original/Original, comparer à v0.4.1.
- Studio → Réglages globaux : quatre formes × trois styles ; vérifier l’aperçu, les états normal/pressé/sélectionné/désactivé, le focus clavier, le thème et le reset dédié. Vérifier la lisibilité à 75/125/200 %, scroll et trois onglets.
- Vérifier le changement en direct des boutons Twitch (sélecteur, commandes, réglages), fermeture du tiroir et MPRIS sans image/hors frameless. Vérifier qu’aucune lecture n’est interrompue, que le tiroir conserve sa coque, que les faders, commandes natives, images et monitoring restent inchangés. Tester les swipes, pinch et chat.
- Relancer pour vérifier la persistance. Rétablir le design des boutons : les autres réglages, le thème et les pages ne doivent pas changer. Réinitialisation globale : Original/Original, comme attendu. Validation QML/Wayland à effectuer sur le poste.

### v0.4.1 : validation du Design System

Lancer `./scripts/test-module.sh design` et `./scripts/test.sh`. `test_design_system.js` teste les tokens réellement chargés, la résolution de couleur, les priorités des états de boutons, les expressions de géométrie de remplissage, la hauteur du fader et les imports. Les anciens tests géométriques résolvent les références aux tokens sans changer leurs attentes. Aucun de ces tests ne remplace un chargement QML.

Sur le poste : sauvegarder la configuration et ouvrir la v0.4.1 dans un dossier séparé. Comparer à la v0.4.0 avec le même layout et thème ; vérifier au minimum EdgeDeck Original et Arctic Light, puis changement de thème à chaud. Tester les boutons Twitch (normal/pressé/sélectionné/désactivé, focus et icônes), la liste et les avatars, les transitions 180/220 ms, le fader Audio à 0/50/100 % au doigt et au clavier, le swipe et mute, la bordure du tiroir seule et les commandes de fermeture, les widgets monitoring personnalisés et le redimensionnement, les trois onglets Studio avec zoom, puis les autres contrôles de la recette historique. Vérifier la lecture derrière le tiroir, le chat, le pan/pinch, le swipe/Overview. Si anomalie, revenir à v0.4.0 sans migration inverse et transmettre le journal QML exact (sans secrets). Rendu et runtime non vérifiés dans le conteneur.

### v0.4.0 : validation de la refactorisation

`./scripts/test-module.sh <module>` (voir `docs/ARCHITECTURE.md`) exécute les tests ciblés et les vérifications communes. Ne remplace jamais `./scripts/test.sh`. `test_module_architecture.js` vérifie les composants montés, aliases, instances uniques et commits réels de saisie avec store simulé, imports relatifs et groupe `anchors` invalide. Les 26 suites historiques sont conservées ; les seules adaptations concernent les emplacements et l'indentation des vérifications statiques. Les harnais de logique du contrôleur restent les mêmes. Ce n'est pas un parseur QML.

Recette ciblée sur le poste : démarrer 0.4.0 depuis un dossier séparé (ne pas lancer 0.3.11 simultanément), vérifier qu'il n'y a pas d'erreur de type/alias/import au lancement ; sélectionner un favori et lire son flux, passer par tous les contrôles de barre et les deux menus, vérifier le grisé/tri/avatars, la qualité/volume, les deux modes vidéo, pinch/pan, split, chat et sa reprise, l'automasquage et le maintien du flux en navigation/Overview. Vérifier les trois tabs de Studio, le zoom par molette, l'aperçu et le catalogue, les dialogues, l'édition de propriétés avec Entrée/Tab/Échap, le déplacement et resize. Ouvrir/fermer le tiroir Audio et régler le volume sans interrompre le live. Comparer à 0.3.11 avec le même layout et thème. Si erreur, revenir à 0.3.11 sans migration inverse et fournir le message QML exact (sans secrets). Aucun test réel Qt/Quickshell dans le conteneur.

## Recette sur le poste cible

Sauvegarder dashboard.json et studio.ini, arrêter l'ancienne version, lancer la nouvelle sans changer les réglages existants. Utiliser une page de test libre pour ne pas déplacer involontairement les widgets de production.

| Domaine | Scénario | Critère de réussite |
|---|---|---|
| Démarrage | `EDGE_STUDIO_OPEN=1 ./launch.sh` | Dashboard sur l'EDGE, Studio sur un autre écran, aucune erreur bloquante QML ; tray et IPC disponibles. |
| Persistance | Redémarrer avec layout existant puis créer une page vide | Pages, IDs, ordre, thème, tailles, filtres et réglages intacts ; page neuve vide. |
| Studio | Déplacer/redimensionner, saisir X/Y/L/H/police, Entrée/Tab/Échap | Pas de collision, saisie stable, valeurs invalides refusées ou bornées selon le contrat existant. |
| Tabs | Zoom 75/100/125/150/200 % ; passer entre Pages et widgets, Réglages globaux et Tiroir ; fenêtre à 900 px puis maximisée | Trois onglets accessibles, texte non coupé verticalement, 2 px logiques en haut, coins supérieurs arrondis, ligne active au bas, scroll réinitialisé à chaque changement, aucun aperçu de page actif dans les réglages. |
| Molette | Ctrl par défaut puis autre modificateur | Zoom par crans, labels zoomés, molette normale transmise, bornes 75–200 %. Diagnostic : EDGE_STUDIO_WHEEL_DEBUG=1. |
| Tiroir — ouverture | Page vide, monitoring, Twitch en plein live et chat caché : glisser depuis le haut de 30 puis 100 px logiques, relâcher ; toucher le trait | Suivi du doigt, annulation sous seuil, ouverture au-delà, tap sur trait. Aucune page changée ni interruption du live. Tester souris et tactile. |
| Tiroir — audio | Ouvrir Audio global, ajuster une piste verticalement, activer mute, parcourir pistes par glissement horizontal ; fermer et comparer avec widget Audio de page | Volume/mute réellement partagés, geste horizontal sur fader ne modifie pas le volume ni la page, aucun clic sur vidéo derrière. |
| Tiroir — style coque | Ouvrir Audio global avec plusieurs pistes ; essayer les huit thèmes, boutons pressés/muets et pistes indisponibles ; comparer au widget Audio de page | Un seul double contour sur le tiroir, aucun titre ACCÈS RAPIDE ou MIXEUR AUDIO dans le tiroir, aucun encadrement du mixeur ni des pistes ; trois marques distinctes sans recouvrir la poignée ni ×. Les flèches restent visibles pour les pistes hors écran ; sans débordement la rangée est masquée. Tester aussi un widget monitoring avec bordure personnalisée : celle-ci reste sur sa page mais pas dans le tiroir. Labels/curseurs sans découpe, contrastes suffisants, gestes et dimensions du tiroir inchangés. Le widget Audio de page et la barre Twitch conservent leur style. |
| Tiroir — fermeture | Glisser depuis en-tête vers le haut sous puis au-dessus du seuil ; bouton ×, extérieur, Échap ; ouvrir et faire trois doigts | Retour à l’état précédent sous seuil ; fermeture au-dessus et avec les autres accès ; Overview fonctionne. Tester animation 0/100/200 %. |
| Tiroir — réglages | Studio → Tiroir : choisir Audio existant avec filtres, une horloge ou un widget MPRIS ; retirer le widget choisi, désactiver le tiroir, relancer | Reprise des rôles, widget d’origine intact, fallback Audio global si supprimé, choix persistant, tiroir fermé au démarrage ; désactivation restaure la bande historique. Lecteurs vidéo/chat/composites système non proposés. |
| Tiroir — coexistence | Swipe horizontal depuis le haut avec bande 18, puis 0 ; pan et pinch vidéo hors bande ; geste trois doigts pendant un glissement ; toucher le fond | Swipe horizontal inchangé avec bande active, pas de swipe depuis bande zéro (18 px réservés au tiroir seulement) ; gestes vidéo et Overview hors bande conservés ; annulation sans activation parasite, fond ne transmet pas le tap. |
| Navigation | Swipe horizontal sous/au-dessus du seuil, dans les deux directions | Les pages suivent le doigt, annulation sous seuil, validation au seuil ou au-dessus. |
| Boucle | Deux pages puis trois ou plus, début/fin, boucle désactivée | Pas de saut visuel ni de duplication de lecteur ; limite correcte hors boucle. |
| Audio | Tap, drag vertical et swipe horizontal sur réglette, pistes hors écran | Le geste horizontal ne change pas le volume, vertical n'avance pas de page ; flèches et filtres fonctionnels. |
| Overview | Trois doigts haut/bas, bouton et IPC, reorder pages, déplacement widget | Miniatures réelles, pas d'activation multimédia accidentelle, collision refusée, ordre et IDs conservés. |
| Twitch | Sélection favori, lecture/son/volume, split, profils Stable/Low/Ultra | Lecture et son continuent sur une autre page et en Overview ; logs de latence sans exposer de secrets. |
| Zoom vidéo — débordement vertical | Activer Zoom vidéo sur un live 16:9, élargir le split pour que la largeur vidéo remplisse la zone ; glisser haut/bas, atteindre les deux limites et inverser, puis glisser horizontalement | Seul Y change pour le recadrage ; image suivant le doigt, aucune bande vide, inversion immédiate ; le swipe horizontal navigue comme avant. |
| Zoom vidéo — débordement horizontal | Rétrécir le split jusqu’à ce que la hauteur vidéo remplisse la zone ; glisser gauche/droite, atteindre les limites et inverser ; glisser verticalement ou en diagonale | Seul X change pour le recadrage ; pas de changement de page au bord, ni de déplacement vertical. Axe dominant verrouillé pendant le geste. Navigation possible via bande supérieure (si activée) ou chat ; vérifier trois doigts. |
| Zoom vidéo — état et redimensionnement | Basculer Image entière puis Zoom ; changer de chaîne ; déplacer le split de part et d’autre du ratio vidéo ; changer la qualité et tester un flux indisponible ; revenir à la page | Recentrage lors du changement de zoom/chaîne et de l’indisponibilité ; offsets bornés sans bande vide après redimensionnement ; pas de glissement hors zoom ou sans débordement. Pas de redémarrage du flux lors du split, du pan ou de la navigation ; chat/volume/favoris préservés. Vérifier souris et tactile, une page et plusieurs pages, avec un widget mis à l’échelle. |
| Pincement vidéo — progression | Depuis Image entière, écarter deux doigts puis les rapprocher ; répéter depuis Zoom vidéo ; atteindre les deux bornes et inverser immédiatement | Zoom fluide de 1× à 4× (au moins le cadrage de remplissage si ratio extrême), proportions intactes, pas de rotation, point focal autant que possible fixe ; bouton reflétant le mode, image entière recentrée à 1× ; aucun redémarrage ni coupure du live. |
| Pincement vidéo — gestes concurrents | Démarrer avec un doigt puis poser le second et pincer ; relâcher un doigt puis les deux ; ajouter un troisième doigt et glisser pour Overview ; tester deux doigts sur chat et split | Le pincement actif annule le swipe/pan engagé, aucun changement de page au relâchement ; le troisième doigt permet le geste Overview existant ; pas de zoom vidéo hors de sa zone. Vérifier la priorité réelle sur l’écran tactile. |
| Pincement vidéo — recadrage | Agrandir jusqu’à dépasser largeur et hauteur, glisser séparément sur les deux axes, atteindre les limites et inverser ; dézoomer, changer split/chaîne, basculer le bouton | Axe dominant verrouillé par geste, aucun déplacement sur axe non recadré, aucune bande vide ajoutée par pan ; bandes normales possibles avant remplissage ; facteur manuel réinitialisé au changement de chaîne, à l’indisponibilité ou au bouton ; navigation toujours disponible hors zone recadrée. |
| Favoris Twitch | Ouvrir la liste avec un direct et un favori hors ligne, sélectionner chacun ; tester un changement de statut sur page active | Hors ligne : nom atténué (65 %), avatar désaturé (50 %) dans la liste et le sélecteur ; en direct : couleurs normales ; actualisation au prochain cycle de 60 s (+ délai réseau), directs puis inconnus puis hors ligne, ordre interne et sélection inchangés. Tester Nord et Arctic Light, avatar indisponible (initiale), défilement et réouverture. |
| Favoris Twitch — tri | Ouvrir un menu mixte, faire passer une chaîne live hors ligne puis inversement (prochain rafraîchissement) ; tester un statut inconnu et une erreur globale ; sélectionner un favori hors ligne | En direct puis inconnu puis hors ligne ; ordre stable dans chaque groupe, sélection conservée, aucun changement de live en cours au rafraîchissement, menu positionné sur le favori sélectionné à l’ouverture. Erreur globale : ordre stocké, pas de grisé. |
| Chat escamotable | Déplacer le split ; masquer/réafficher plusieurs fois pendant un live, avec suivi puis avec historique en pause ; répéter avec son propre chat et un chat externe | Panneau et séparateur cachés, vidéo toute largeur, barre flottante puis masquée ; appui simple et icône chat pour réafficher. Retour au ratio antérieur et aux commandes ; chat alimenté, compteur de pause et historique non réinitialisés, pas de reconnexion ni redémarrage vidéo. |
| Chat escamotable — zoom/gestes | Masquer en mode Image entière puis Zoom et après un pincement ; glisser sur les axes recadrés, naviguer par ↔ Pages même bande supérieure désactivée, faire trois doigts ; réafficher, tester le split et la sortie d’immersion dans les deux états | Cadrage recalculé sans bandes ajoutées par pan, facteur/mode conservé ; pas de geste résiduel au clic, navigation et retour chat toujours accessibles, immersion indépendante. Vérifier également widget mis à l’échelle et thème clair. Au redémarrage, chat visible. |
| Barre Pro — rendu | Ouvrir Twitch Favoris avec chat affiché ; changer le split, thème Original puis Arctic Light, bande globale 0/18/40, widget mis à l’échelle | Barre unique 48 px logiques, commandes 40 px et icônes 20 ; pas de hauteur réservée à la vidéo ni de chevauchement avec bande globale dans un widget utilisable. Texte/avatars lisibles ; en split étroit, en-tête chat décalé si besoin. Point vert uniquement pour direct confirmé. |
| Barre Pro — largeur ancrée | Ancrer au-dessus du chat, redimensionner le split de la largeur maximale à la minimale puis retour | Barre entièrement contenue, max 472 px ; sélecteur visible à partir de 414 px utiles, six boutons et poignée en compact, réduction proportionnelle sous 300 px utiles. Aucun débordement. |
| Barre Pro — menus compacts | En chat étroit, ouvrir Réglages puis Choisir un favori ; élargir/rétrécir le chat ; désancrer | Menus lisibles et bornés au widget ; menu favoris fermé au passage en compact. Barre flottante et cooldown 1500 ms restaurés. Vérifier également l’accès aux boutons après redimensionnement tactile. |
| Barre Pro — délai | Hors ancrage, avec ou sans chat, attendre 2 s, toucher vidéo (y compris arrêt/chargement), toucher à nouveau | Disparition après 1,5 s libre + fondu 180 ms, réapparition et masquage au tap. Aucune commande invisible interceptant la vidéo. |
| Barre Pro — menus | Chat masqué, ouvrir favoris et menu … tour à tour, attendre 5 s ; sélectionner/ajouter/retirer, ouvrir Web, changer qualité/volume, mode allégé ; toucher hors menu, puis attendre | Menus restent ouverts tant que utilisés, aucun tap parasite ; sélecteur/grisé/tri et toutes les actions antérieures préservés. Fermeture au tap extérieur sur vidéo ; temporisation repart après fermeture. Vérifier qualité et volume persisté, sans redémarrage du flux sauf changement de qualité/chaîne explicite. |
| Barre Pro — gestes/Overview | Chat masqué, faire pan vertical/horizontal, swipe de page, pincement, appui long, puis geste trois doigts ; tester barre visible/cachée et zone ↔ Pages (trait) avec bande supérieure désactivée | Aucun geste recadrage/swipe/pincement ne bascule la barre ; minuterie suspendue pendant les interactions, reprise après relâchement. Navigation et Overview accessibles. Menus fermés et commandes cachées dans Overview, barre réaffichée au retour ; aucun arrêt du stream. |
| Favoris Twitch — dimensions | Ouvrir le menu, comparer avec le sélecteur, faire défiler et sélectionner au doigt un favori hors ligne et un favori live | Ligne 36 px logiques contre sélecteur 40 px ; avatars 24 contre 30, noms 16 contre 18. Aucun chevauchement ni texte coupé verticalement ; ligne entière cliquable, noms longs élidés, coche et grisé conservés. |
| Favoris Twitch | Lancer depuis un terminal, ouvrir le widget avec au moins un favori hors ligne | Vérifier `[EdgeDeck favorites] live=N offline=N unknown=N`. Si `offline>0` mais aucun grisé, investiguer le rendu QML ; si `unknown>0`, relever `status_error` éventuel. Ne pas partager les autres logs non expurgés. |
| Favoris Twitch | Simuler une indisponibilité réseau ou API, puis rétablir ; revenir après une autre page | Aucun nouveau grisé sur échec ; dernier avatar préservé si la récupération de profils échoue, statut rafraîchi au retour selon la temporisation ; lecture et chat non interrompus par la collecte. |
| Vidéo locale | Lecture puis quitter la page | Pause, contrairement au live Twitch. |
| Chat (les trois) | Emotes carrées et rectangulaires, badges, long texte, lien, copie | Proportions correctes, texte de secours, lien au tap seulement, copie partielle/entière, pas d'injection HTML. |
| Chat (les trois) | Remonter, recevoir des messages jusqu'au plafond de 100, reprendre | Bouton absent au direct, compteur croissant pendant pause, position non ramenée de force en bas, clic ou retour manuel réactive le suivi. |
| MPRIS | Lancer Spotify/VLC/navigateur compatible, jouer/pause/next/prev | Détection, pochette ou fallback, capacité contrôlée, swipe sans activation ; tester changement de lecteur. |
| Monitoring | Preset, CPU/RAM/GPU/NVMe, styles, sources et simulation | Valeurs réelles, historique au fil du temps, absence explicite des capteurs, simulation sans effet sur écran. |
| Sondes | Cible locale autorisée, SMART accessible | Pas de trafic avant saisie d'une cible, pas de sudo, données indisponibles explicites. |

## Isolation facultative

Un layout temporaire peut être essayé en définissant `EDGE_STUDIO_CONFIG` vers un dossier distinct. Cela n'isole pas les fichiers Twitch/audio legacy : ne pas lancer deux instances concurrentes. Pour un rollback, arrêter la nouvelle version, relancer l'ancienne depuis son dossier, restaurer le layout sauvegardé uniquement si nécessaire. Pour un bug, transmettre version, zone concernée, étapes et extrait de log expurgé.

### Icônes Son/Muet et largeur des pistes (v0.4.9)

- Dans une page Audio puis dans le tiroir, toucher le haut-parleur : vérifier passage ondes/croix, absence de changement de volume, mise à jour lors d’un mute externe, infobulle et accès clavier, piste indisponible non actionnable.
- Tester les huit thèmes, forme/style de bouton, poids/taille des icônes et les deux états. Le muet doit rester identifiable sans couleur.
- Studio → Réglettes : déplacer le curseur de 70 à 150 px, vérifier aperçu puis application et sauvegarde au relâchement, clavier, Auto et reset ; relancer pour vérifier la persistance. Vérifier la largeur des colonnes, l’indépendance de l’épaisseur et le maintien des zones de faders.
- Depuis le dernier canal visible, réduire la largeur pour vérifier le bornage du scroll ; élargir pour vérifier le swipe horizontal dans le tiroir, flèches en page et absence de changement de volume lors du swipe. Vérifier que la sélection v0.4.8 est intacte.

### Sélection des pistes du tiroir (v0.4.8)

- Dans Studio → Tiroir, sélectionner Audio global, activer la sélection personnalisée et ne conserver que quelques sorties/entrées/applications. Ouvrir le tiroir : seules ces pistes sont affichées, volumes et mute inchangés.
- Sélectionner un widget Audio existant sur une page et vérifier que la sélection du tiroir ne modifie pas les filtres de la page. Tester le mode automatique : héritage des filtres restauré.
- Débrancher/rebrancher une piste sélectionnée (même clé PipeWire), lancer une nouvelle application non sélectionnée, tester la liste vide et les actions globales. Changer de widget et relancer EdgeDeck : le choix du tiroir est conservé. Vérifier la lisibilité de la liste à tous les zooms et son défilement, y compris pour de nombreux périphériques.
- Vérifier les gestes horizontaux et verticaux ainsi que l’absence de changement de volume lors de la sélection.

### Réordonnancement et largeur du tiroir (v0.4.10)

- Maintenir le nom d’une piste 450 ms, glisser à gauche/droite, vérifier déplacement visuel, cible et sauvegarde au relâchement. Tester première/dernière piste, défilement aux bords, annulation et ordre après relance. Vérifier deux widgets et le tiroir avec ordres différents.
- Depuis l’en-tête, glisser rapidement : scroll du tiroir ou navigation de page, sans réordonnancement. Depuis la réglette : vertical = volume, horizontal = navigation/scroll, aucun changement de volume pendant déplacement de piste. Tester mute et fermeture du tiroir.
- Sélectionner 0, 1, 2 puis de nombreuses pistes dans Studio. Tester Auto et largeurs 70, 77, 150 px, apparition/disparition des périphériques, raccord évasé/contour, stabilité du scroll, redimensionnement sans clipping du header. Vérifier l’ordre retrouvé si la clé reste stable, nouvelles pistes en fin, reset de l’ordre du tiroir sans changement des filtres.

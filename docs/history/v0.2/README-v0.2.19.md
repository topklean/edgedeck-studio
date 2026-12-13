# EdgeDeck Studio v0.2.19 — Chat Resume Live

## Reprendre le direct (v0.2.19)

Les trois chats affichent un bouton accentue en bas lorsque le suivi automatique est suspendu et que de nouveaux messages arrivent. Le nombre de messages recus depuis la pause est affiche (999+ au-dela). Un clic reprend le suivi et rejoint le dernier message; revenir manuellement en bas efface aussi le compteur. Le compteur ne depend pas de la taille de l historique limite a 100 messages. Voir `UPDATE-v0.2.19.md`.

## Proportions des emotes (v0.2.18)

Les trois chats utilisent la taille native de chaque image chargee pour calculer sa largeur et sa hauteur avec un facteur unique. La hauteur habituelle est conservee sauf si la largeur du chat impose une reduction. Les emotes en attente ou sans dimensions valides restent en texte. Liens, copie, badges et gestes inchanges. Voir `UPDATE-v0.2.18.md`.

## Liens et copie du chat (v0.2.17)

Les trois chats affichent les liens HTTP/HTTPS et `www.` dans la couleur d'accent du thème. Un clic court ouvre le navigateur par défaut. Un clic droit ou appui long ouvre un panneau de sélection du message : sélectionner une partie du texte, Ctrl+C, Copier la sélection, ou Tout copier. Le texte brut conserve les noms des emotes. Aucun lien n'est préchargé ni ouvert automatiquement. Les swipes restent disponibles hors du panneau. Le correctif d'onglets `contentHeight: availableHeight` confirmé sur le poste est intégré. Voir `UPDATE-v0.2.17.md`.


## Onglets sans espace inférieur (v0.2.16)

Géométrie explicite avec Qt Quick Templates, marge haute de 2 px logiques, trait actif directement au-dessus du séparateur, contour fin et coins supérieurs arrondis suivant le zoom. Le raccourci molette reste identique.

## Onglets compacts (v0.2.15)

Les onglets sont ancrés à 2 px logiques du haut de la fenêtre, avec des coins supérieurs de rayon 5 px, sans retrait de style Qt. Le zoom des libellés, les commandes et le raccourci molette restent inchangés. Voir `UPDATE-v0.2.15.md`.

## Correctif molette (v0.2.14)

Le gestionnaire `WheelHandler` est remplacé par une `MouseArea` dédiée sans bouton accepté. Le filtre des modificateurs est effectué après réception de l’événement. Les deltas pixel et les axes horizontaux remappés par Maj sont pris en charge. La molette normale reste transmise aux contrôles. Voir `UPDATE-v0.2.14.md` pour le diagnostic.

## Raccourci de zoom (v0.2.13)

Dans **Réglages globaux → Apparence → Raccourci zoom**, choisir Ctrl (défaut), Maj, Alt, Super, Ctrl+Maj, Ctrl+Alt ou Désactivé. Maintenir le modificateur choisi et tourner la molette verticale pour modifier le zoom de 10 points par cran, entre 75 et 200 %. La molette sans modificateur conserve le défilement. Le raccourci est mémorisé dans `studio.ini` et réinitialisable depuis Studio. Les onglets suivent le zoom. Niri peut intercepter certaines combinaisons (notamment Super), auquel cas choisir Ctrl. Voir `UPDATE-v0.2.13.md`.

## Nouveau : zoom des onglets Studio (v0.2.12)

Les libelles, la hauteur, la largeur preferee et le soulignement des onglets suivent le zoom de Studio (75 a 200 %). La barre reste fixe au-dessus du contenu defilant. Les autres commandes de la barre conservent leur taille.

## Onglets Studio (v0.2.11)

Les vues Pages et widgets et Réglages globaux utilisent une barre d’onglets Qt fixe en haut de Studio, indépendante du zoom et du défilement. L’onglet actif est souligné avec la couleur du thème. Aucun changement de format de configuration.

## Nouveau : réglages globaux (v0.2.10)

Dans Studio, ouvrir **Réglages globaux** pour modifier le seuil de swipe (5–90 %), la boucle, le bouton Overview, le geste à trois doigts, les animations, la bande tactile supérieure, les indicateurs de pages, le thème et le zoom. Les réglages sont appliqués et sauvegardés immédiatement ; Entrée valide les champs numériques. Les anciens layouts conservent leurs valeurs et utilisent les réglages historiques par défaut. Voir `UPDATE-v0.2.10.md`.

## Nouveau : vue d’ensemble (v0.2.9)

Glisser **trois doigts vers le haut** sur le XENEON EDGE ouvre une vue d’ensemble des pages EdgeDeck, et vers le bas la ferme. Les widgets existants sont réduits à l’échelle dans leurs pages, sans nouvelle instance de lecteur vidéo. En mode **Pages**, un appui ouvre la page et un glisser-déposer change son ordre. En mode **Widgets**, déplacer un widget dans une zone libre de la même page ou d’une autre page ; un cadre indique la destination valide (accent) ou invalide (rouge). Les déplacements sont sauvegardés automatiquement. Un appui sur un widget dans ce mode ouvre sa page et le sélectionne dans Studio. Le bouton ▦ en haut à droite, le menu tray et `./overview.sh` permettent aussi d’ouvrir ou fermer la vue. Échap ou Fermer pour revenir. La vue ne contrôle pas les fenêtres du compositeur Niri. Aucune nouvelle dépendance. Voir `UPDATE-v0.2.9.md` pour les limites et la recette tactile.

## Nouveau : emotes et badges Twitch (v0.2.8)

Les trois chats utilisent le composant commun `core/ChatMessageContent.qml`. Les emotes officielles sont récupérées depuis les fragments EventSub et les badges depuis les catalogues Helix globaux et de la chaîne. Les emotes sont statiques, même si Twitch propose une animation. Les badges non résolus sont omis et le nom des emotes reste visible si leur image ne charge pas. Le cache des catalogues est en mémoire, revalidé à la reconnexion après une heure (après 60 secondes en cas d’erreur). Aucun nouveau scope OAuth ni paquet. Voir `UPDATE-v0.2.8.md`.

Application complète pour Arch Linux, Quickshell 0.3.x, Qt Multimedia 6.10+ et Niri/Wayland, XENEON EDGE 2560 × 720 (DP-3). Toutes les versions 0.2.0 à 0.2.8 sont intégrées, icônes incluses. Aucun secret ni fichier de configuration utilisateur n'est inclus.

## Installation / mise à jour

Arrêter EdgeDeck (Ctrl+C ou Quitter dans la tray). Sauvegarder le layout avant de lancer cette nouvelle version :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.json" "$cfg/dashboard.pre-v0218.json"
# Depuis le répertoire parent de l'installation actuelle :
unzip ~/Downloads/edgedeck-studio-v0.2.18.zip
cd edgedeck-studio-v0.2.18
chmod +x launch.sh studio.sh overview.sh
EDGE_OUTPUT=DP-3 EDGE_STUDIO_OUTPUT=DP-1 EDGE_STUDIO_OPEN=1 ./launch.sh
```

Les utilisateurs de v0.2.6 n'ont pas de dépendance obligatoire supplémentaire. Première installation uniquement :

```bash
sudo pacman -Syu --needed quickshell qt6-multimedia qt6-svg pyside6 streamlink python-websockets
```

Optionnel, uniquement pour les fonctions correspondantes : `smartctl` (smartmontools), `ping` (iputils), `dig` (bind), `iw`, `ip` (iproute2), `nvidia-smi` (pilote NVIDIA), outils Docker/Podman/libvirt déjà configurés. Ne pas modifier les permissions des disques, journaux ou sockets pour rendre un widget disponible. Ne pas exécuter EdgeDeck en root. Les capteurs nécessitent leur pilote noyau. Aucun nouvel accès réseau implicite pour le monitoring ; les sondes Ping/DNS ne sont actives que pour les cibles saisies.

Lancement quotidien : `./launch.sh`. Ouvrir Studio depuis la tray ou via `./studio.sh` dans un second terminal. La configuration existante est reprise automatiquement. Pour une configuration neuve, la page initiale reste vide. La fenêtre Studio est demandée sur DP-1 ; le compositeur Wayland peut choisir son emplacement. Conserver Niri/Noctalia tels quels sauf besoin d'une règle de fenêtre (exemple niri-window-rule.kdl).

## Nouveau : commandes multimédias MPRIS (v0.2.7)

Dans Studio, catégorie **Multimédia**, ajouter les widgets Média précédent, Lecture / pause · pochette, Média suivant, Contrôleur multimédia ou Média en cours · titre / artiste. Les cinq widgets sont redimensionnables, et le contrôleur groupé contient les trois boutons et le titre. L'aperçu Studio est passif : cliquer dessus sélectionne le widget pour l'édition, sans commander le lecteur.

Le service partagé `core/MediaService.qml` utilise `Quickshell.Services.Mpris` (bus D-Bus de session). Aucune dépendance supplémentaire, aucun polling `playerctl`. Il sélectionne un lecteur en cours de lecture en priorité, conserve le lecteur précédent en cas d'égalité, puis privilégie un lecteur en pause. Dans les propriétés d'un widget multimédia, le sélecteur Lecteur MPRIS permet de choisir explicitement un lecteur pour toute la session. Si celui-ci disparaît, le mode automatique sert de repli ; s'il revient avec le même nom D-Bus, il redevient prioritaire. Cette sélection n'est pas persistée. Noctalia utilise également MPRIS, mais EdgeDeck ne lit pas ses préférences de sélection ou de blacklist.

La pochette `trackArtUrl` (MPRIS `mpris:artUrl`, URL locale file:/// ou HTTP(S)) est affichée sur Lecture/Pause. En cas d'absence ou d'erreur, l'icône du lecteur est recherchée dans les entrées desktop et le thème d'icônes ; en dernier recours, un pictogramme vectoriel reste affiché. Les pictogrammes changent selon l'état réel du média. Le chargement éventuel d'une pochette distante implique une requête vers son hébergeur. Aucune commande non supportée par le lecteur n'est envoyée. Une pression relâchée déclenche la commande ; un swipe horizontal navigue à partir du bouton sans déclencher le média. L'aperçu, les pages et les thèmes restent compatibles avec les configurations v0.2.6. Aucun média ne démarre simplement parce qu'un widget est ajouté.

Diagnostic en lecture seule : `busctl --user list | grep org.mpris.MediaPlayer2`. Spotify, VLC, Firefox/Chromium et autres lecteurs doivent exposer MPRIS ; certaines vidéos web n'exposent ni pochette ni précédent/suivant. Les lecteurs internes EdgeDeck ne sont pas automatiquement publiés en MPRIS par ce changement. Noctalia et EdgeDeck peuvent agir sur un même lecteur sans se bloquer.

Références : https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Mpris/MprisPlayer/ et https://docs.noctalia.dev/noctalia/v5.6.0/ipc/media-and-ui/.

Validation v0.2.7 : 48 tests Python ; 8 scripts JavaScript (dont 68 assertions spécifiques MPRIS). Le rendu QML et l'interaction effective avec un lecteur D-Bus réel sous Niri ne sont pas validés dans l'environnement de construction (Quickshell et qmllint absents). En cas de retour à v0.2.6, restaurer le layout `dashboard.pre-v027.json`, car l'ancienne version ne reconnaît pas les cinq nouveaux types de widgets.

## Nouveau : modèle Monitoring et aperçu graphique

1. Ouvrir Studio (tray bar ou `./studio.sh`). Dans la colonne PAGES, cliquer sur **+ Exemple Monitoring**.
2. Une nouvelle page est ajoutée et sélectionnée sur le XENEON EDGE. Les autres pages et le thème actif restent inchangés. Pour retrouver les couleurs de fond de la maquette, sélectionner EdgeDeck Original (cela change le thème global).
3. Le modèle comporte neuf widgets indépendants : quatre anneaux CPU/GPU/RAM/VRAM, un panneau de températures, deux historiques CPU/GPU, un graphique RX/TX et un panneau de stockage. Les widgets restent déplaçables et redimensionnables. Les jauges affichent la valeur au centre. Les historiques sont constitués au fil des mesures réelles ; aucun historique n’est inventé.
4. Les panneaux Températures, Réseau RX/TX et Stockage sont également disponibles séparément dans la catégorie Monitoring. Le panneau de températures utilise le CPU, le GPU et les capteurs NVMe/carte mère identifiés ; une valeur absente est affichée par un tiret. Le stockage affiche les points de montage réellement détectés (nombre de lignes selon la hauteur). RX/TX sont les débits agrégés des interfaces hors loopback, en Mo/s. Pour une interface ou un capteur spécifique, utiliser les widgets unitaires existants. Les panneaux groupés ont leur propre présentation, et la couleur, le titre, le fond, les bordures, la police et la géométrie restent personnalisables. La durée d’historique est réglable pour RX/TX.
5. Dans les propriétés d’un widget unitaire, le sélecteur de style est suivi d’un aperçu utilisant le même composant QML que l’écran. La palette applique la couleur en direct. La case **Simuler une valeur (aperçu seulement)** active un curseur de 0 à 100 et des données de démonstration explicitement marquées. Le curseur ne modifie ni les données du collecteur ni le widget affiché sur l’EDGE. Les mesures réelles sont le mode par défaut. Les paramètres graphiques sont appliqués et sauvegardés comme auparavant.

La première page d’une installation vierge reste vide. Le modèle est opt-in et ne remplace aucune page. Les limites de 32 pages et 128 widgets restent en vigueur.

## Nouveautés

94 métriques de monitoring, 117 entrées de catalogue au total, filtre par groupe et recherche. Le registre complet des métriques est dans `backend/monitor_catalog.json`. Chaque métrique peut être instanciée plusieurs fois, avec une source différente (cœur, capteur, carte, disque, interface, service). Les types hérités conservent leurs identifiants et leurs contraintes de géométrie.

9 styles explicites : valeur, anneau, barre horizontale, courbe, aire, barres multiples, jauge semi-circulaire avec aiguille, tableau, état. Le style Auto choisit celui du registre. Les styles incompatibles ou sans échelle retombent sur la valeur numérique/texte ; les tableaux et barres multiples nécessitent des lignes de données (par exemple cœurs ou processus).

Dans Studio : cliquer sur un widget, sélectionner la source, le style, la taille de police, la période d'affichage (1/2/5/10 s), l'historique (30 s à 1 h), l'échelle, les seuils supérieurs d'avertissement/critique, les couleurs personnalisées #RRGGBB, le fond, les bordures, le titre, la légende et les statistiques min/moy/max. Saisie au clavier ; Entrée ou Tab valident, Échap annule. Les dimensions restent sur la grille 64 × 18. Le seuil 0 désactive l'alerte ; max 0 sélectionne l'échelle automatique (le maximum natif s'il est disponible, sinon les courbes s'adaptent). Une unité personnalisée change seulement le libellé, pas la conversion. Historique local en mémoire, non restauré au redémarrage ; moyenne arithmétique des échantillons affichés, pas moyenne pondérée. Le rendu peut ne pas montrer toutes les lignes d'un tableau si le widget est trop petit.

## Collecte et conventions

Un processus Python `backend/monitoring.py` partagé émet un JSON par seconde. CPU/RAM, compteurs réseau et disque via /proc et sysfs. Les calculs de débit utilisent le temps réel entre échantillons ; les compteurs réinitialisés ne produisent pas de delta négatif artificiel. Activité disque basée sur le temps occupé, latence = temps cumulé lectures/écritures divisé par opérations terminées, secteurs Linux de 512 octets. Mo/s décimaux ; Gio/Mio binaires. PSI avg10 et sources some/full selon le noyau. CPU processus en % d'un cœur (peut dépasser 100 %). RAM utilisée = total - disponible. Swap à capacité nulle : pourcentage indisponible, pas zéro arbitraire.

Les collectes plus coûteuses sont asynchrones et mises en cache : hwmon/GPU ~2 s, points de montage et détails réseau ~5 s, services/inventaires ~30 s, SMART ~5 min. Les commandes GPU, services, journaux, conteneurs, paquets et SMART sont conditionnées par les widgets concernés. Les périodes d'affichage ne rendent pas un capteur plus rapide que sa source. Les graphiques ne répètent pas un échantillon de cache déjà observé ; ils sont bornés et le dessin est limité à environ un point par pixel horizontal.

GPU : AMD sysfs et NVIDIA nvidia-smi ; la disponibilité dépend du pilote. Intel GPU, FPS/frametime via MangoHud, UPS NUT, IP publique, AUR, puissance totale de la machine, throttling et état VPN détaillé ne sont pas inclus dans cette version. Certains capteurs (AIO, hotspot, VRAM, RAPL, batterie, SMART) peuvent être absents ou protégés. NVMe percentage_used est l'estimation d'endurance consommée fournie par le disque. La santé SMART n'est pas un diagnostic complet. Les mises à jour Pacman utilisent uniquement les bases locales (potentiellement anciennes) ; aucune synchronisation automatique. Les VM libvirt correspondent à l'inventaire, pas à une mesure d'utilisation. La quantité d'erreurs journald affichée correspond aux dix dernières accessibles, pas au total historique.

## Sondes opt-in

Pour Ping/Jitter/Pertes ICMP/DNS, sélectionner le widget puis saisir une adresse IP ou un nom d'hôte dans Cible IP / DNS. Pas d'URL, de commande ni de shell. Jusqu'à 8 cibles ICMP et 8 cibles DNS simultanées ; cadence cible de 5 s, allongée si la collecte est lente. ICMP : pertes calculées sur les 20 dernières tentatives valides, jitter = moyenne des différences absolues entre RTT consécutifs réussis. Une erreur de commande n'est pas assimilée à une perte réseau. DNS : `dig` avec le résolveur configuré, requête A, temps rapporté par dig (cache possible). En l'absence de cible ou de données, affiche Indisponible/Cible à configurer. SMART utilise `smartctl -j -n standby -H -A` sur les périphériques accessibles sans élévation ; un disque en veille ou inaccessible peut rester indisponible.

## Fonctionnalités conservées

8 thèmes dont EdgeDeck Original et Nord ; zoom Studio 75–200 % ; pages et widgets dynamiques ; swipe fluide avec seuil configurable (25 % par défaut) ; gestes directionnels chat/mixeur ; mixeur PipeWire vertical avec filtres persistants ; favoris Twitch, avatars, lecture Auto, volume mémorisé, profils de latence, lecture en arrière-plan, vidéos locales. Les sources Twitch existantes et le fichier audio restent dans `~/.config/edge-deck/`. Twitch utilise toujours le lecteur natif Qt Multimedia / Streamlink, pas WebEngine. Le changement de métriques ne modifie pas le backend Twitch. L’aperçu central affiche les vrais widgets de monitoring ; Twitch, audio, vidéo et autres modules restent schématiques pour éviter de lancer une seconde instance du lecteur ou des services. L’historique de l’aperçu est constitué localement pendant son affichage.

## Tests et recette sur Arch

```bash
python3 -m unittest discover -s tests -p 'test_*.py'
for test in tests/test_*.js; do node "$test" || break; done
bash -n launch.sh studio.sh
# Echantillon local en lecture seule (Ctrl+C pour stopper) :
python3 -u backend/monitoring.py
```

Node.js est facultatif pour les tests. Les tests ont été exécutés dans le conteneur de préparation ; il n'a pas de Quickshell, qmllint, session Niri ou périphériques PipeWire du poste cible. Le rendu QML et la disponibilité matérielle restent à valider sur Arch. Vérifier CPU/RAM, source GPU, source NVMe/interface, changement de styles et thème, modification numérique, sauvegarde/redémarrage, swipe depuis un widget et lecture Twitch en arrière-plan. Pour tester Ping, utiliser d'abord la passerelle locale ; ne pas sonder un réseau sans autorisation. Ne pas transmettre de secrets, URLs HLS signées ou journaux complets non expurgés.

## Retour arrière

Quitter v0.2.6, restaurer le fichier sauvegardé avant de relancer v0.2.5 :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.json" "$cfg/dashboard.v026.json"
cp -a "$cfg/dashboard.pre-v026.json" "$cfg/dashboard.json"
```

Les nouveaux types de widgets ne sont pas reconnus par les anciennes versions ; ne pas réutiliser le nouveau JSON sans restauration. Les favoris et jetons Twitch ne sont pas remplacés. Aucune modification Niri/Noctalia ou configuration audio système effectuée par le ZIP.

## Références techniques

- Linux I/O : https://docs.kernel.org/admin-guide/iostats.html
- Qt Canvas : https://doc.qt.io/qt-6/qml-qtquick-canvas.html
- NVIDIA SMI : https://docs.nvidia.com/deploy/nvidia-smi/

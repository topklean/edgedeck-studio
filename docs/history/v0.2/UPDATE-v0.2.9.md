# EdgeDeck Studio v0.2.9 — Overview

Archive cumulative de la v0.2.8. Aucune nouvelle dépendance ; aucune modification de Niri, Noctalia, PipeWire ni des autorisations Twitch.

## Fonctionnement

- Trois doigts ensemble vers le haut : ouvre la vue d’ensemble des pages d’EdgeDeck. Vers le bas : ferme la vue. Le geste utilise un DragHandler Qt Quick filtré sur le touchscreen, trois points exactement, un déplacement vertical dominant et un seuil de 32 pixels du canvas (après activation du gestionnaire). Il ne s'agit pas d'une commande du compositeur Niri.
- Les miniatures utilisent les widgets déjà instanciés, avec interpolation de position et d’échelle sur 230 ms. Tous les widgets des pages sont visibles en overview ; la taille des miniatures diminue quand le nombre de pages augmente (jusqu'à 32). Les commandes internes des widgets sont désactivées en overview.
- Mode Pages (par défaut) : toucher une page pour l'ouvrir ; déplacer une miniature sur une autre pour l'insérer à sa position. Relâcher hors d'une page annule. Le surlignage indique la destination. L'ordre des autres pages est conservé.
- Mode Widgets : déplacer un widget sur une zone libre de la même page ou d’une autre. La destination est alignée sur la grille 64 × 18 et reste dans la page. La taille et les paramètres sont conservés. Une collision annule le déplacement (cadre rouge) ; un cadre de couleur accent indique une destination valide. Toucher un widget ouvre sa page et le sélectionne dans Studio. Toucher le titre d'une page l'ouvre.
- Bouton ▦ (en haut à droite), menu tray Vue d’ensemble, ou `./overview.sh` / `quickshell -p "$PWD/shell.qml" ipc call edgedeck overview`. Le script et la tray basculent le mode. Échap ou bouton Fermer pour quitter. En cas d'interception du geste par Niri, le bouton et l'IPC restent des alternatives.
- Le déplacement modifie la ligne du ListModel existante (pas de recréation de l'instance par le code). Les pages Twitch continuent d'utiliser leur logique de lecture en arrière-plan, les vidéos locales gardent leur politique précédente (pause si changement de page).
- La navigation à un doigt conserve son seuil de 25 %. Les MouseAreas manuelles permettent désormais la reprise du geste par le gestionnaire multi-points ; la cohérence des gestes réels est à confirmer sur le matériel.

## Installation

Arrêter v0.2.8, sauvegarder le fichier de configuration puis décompresser dans un nouveau dossier :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.json" "$cfg/dashboard.pre-v029.json"
unzip ~/Downloads/edgedeck-studio-v0.2.9.zip
cd edgedeck-studio-v0.2.9
chmod +x launch.sh studio.sh overview.sh
./launch.sh
```

Ne pas lancer les deux versions simultanément. Les fichiers de configuration et les jetons ne sont pas inclus dans le ZIP.

## Recette sur le XENEON EDGE

1. Ouvrir la vue par le bouton ▦, puis Fermer ; essayer ensuite trois doigts vers le haut/bas sur le fond, les graphiques, le chat et le mixeur.
2. En mode Pages, déplacer une page, vérifier l'ordre et sélectionner une autre page. Fermer et relancer : l'ordre doit être mémorisé.
3. En mode Widgets, déplacer un widget dans une zone libre, essayer un emplacement occupé (refus attendu), puis déplacer vers une autre page et vérifier sa configuration dans Studio.
4. Jouer un stream Twitch, ouvrir et fermer l'overview, déplacer la page Twitch : vérifier continuité audio et vidéo. Tester les gestes horizontaux et verticaux ordinaires après fermeture.
5. En cas de geste non détecté, utiliser le bouton ▦ ou `./overview.sh`. Confirmer que le périphérique est un touchscreen multi-touch reconnu, et que Wayland transmet trois points à l'application. Aucun accès à `/dev/input` ni modification des permissions système n'est nécessaire pour le fonctionnement prévu.

## Vérification et limites

Tests exécutés : 61 tests Python, 10 scripts JavaScript dont 33 437 assertions de géométrie, seuils et mutations du modèle pour cette fonctionnalité. Les tests de mutations exécutent les fonctions QML extraites avec des doubles ListModel JavaScript, pas un vrai moteur QML. Vérification des scripts bash et intégrité ZIP. Aucun moteur Quickshell/Qt 6 ni périphérique tactile multi-touch dans l'environnement de construction : rendu, prise de geste exclusive par Qt, éventuelle interception du compositeur et continuité vidéo restent à valider sur ton poste. Les miniatures sont dynamiques, donc plus de widgets sont rendus simultanément tant que la vue est ouverte. Avec beaucoup de pages, elles deviennent petites ; pas de zoom/pagination dans cette première version. Pas de gestion des fenêtres externes (Firefox, etc.) ni de redimensionnement de widget depuis la vue d’ensemble.

Référence Qt : https://doc.qt.io/qt-6.12/qml-qtquick-draghandler.html
Référence Niri : https://niri-wm.github.io/niri/Gestures.html

## Retour arrière

Arrêter v0.2.9 et relancer v0.2.8. Le format JSON reste le même ; les déplacements peuvent être conservés. Pour retrouver les anciennes positions, restaurer `dashboard.pre-v029.json` en lieu et place de `dashboard.json`, après sauvegarde de la configuration courante.

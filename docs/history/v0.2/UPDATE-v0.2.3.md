# EdgeDeck Studio v0.2.3 — Zoom & gestes directionnels

Prérequis : EdgeDeck Studio v0.2.2 (incluant le moteur de swipe de v0.2.1). Aucun nouveau paquet. Ce correctif contient quatre fichiers applicatifs : `studio/StudioWindow.qml`, `widgets/AudioMixer.qml`, `widgets/WidgetHost.qml`, `core/Swipe.js`. Les autres fichiers, profils de latence, lecteurs et backends restent inchangés.

## Installation

Arrêter EdgeDeck. Depuis la racine du projet :

```bash
mkdir -p .backup-v022/{core,studio,widgets}
cp core/Swipe.js .backup-v022/core/
cp studio/StudioWindow.qml .backup-v022/studio/
cp widgets/{AudioMixer,WidgetHost}.qml .backup-v022/widgets/
unzip -o ~/Downloads/edgedeck-studio-v0.2.3-zoom-gestures.zip
./launch.sh
```

## Zoom Studio

La barre fixe Zoom Studio offre −, + et retour à 100 %. Plage 75–200 %, pas de 10 points (bornés aux extrêmes), valeur initiale 125 %. Le zoom s'applique à l'éditeur et à l'aperçu, jamais aux dimensions du dashboard sur DP-3. Si le contenu ne tient plus dans la fenêtre, les barres de défilement permettent d'accéder au reste. La préférence est enregistrée dans `studio.ini` à côté de `dashboard.json`, sans modifier le schéma de ce dernier. Le dossier est celui de `EDGE_STUDIO_CONFIG` ou le dossier standard. Les déplacements et redimensionnements de blocs continuent à utiliser les coordonnées de la grille.

## Mixeur audio

Un geste sur une réglette ne modifie pas le volume avant identification du sens. Après 6 pixels logiques du canvas, le sens dominant est verrouillé jusqu'au relâchement. Horizontal = changement de page, vertical = réglage du volume. Un appui sans déplacement règle le volume à la position de relâchement. Le seuil de page reste 25 % de la largeur. Les gestes horizontaux sur les pistes ne font plus défiler les pistes elles-mêmes ; si les pistes débordent, utiliser les flèches du mixeur (ou sa barre de défilement). Les boutons Son/Muet restent des commandes distinctes. Les filtres de pistes et l'audio PipeWire existants sont conservés.

## Validation sur la machine

1. Ouvrir Studio, choisir 150 %, fermer et relancer : vérifier la persistance du zoom, les propriétés visibles et la possibilité de déplacer/redimensionner un bloc. Vérifier que la taille réelle sur DP-3 reste inchangée.
2. Créer au moins deux pages et placer le mixeur sur l'une d'elles. Faire un geste vertical sur une réglette, puis un swipe horizontal sur la même réglette : le premier doit modifier le volume, le second déplacer la page sans modifier le volume. Tester à 24 % et 25 % de la largeur et dans les deux sens.
3. Tester un geste diagonal, le relâchement et les limites première/dernière page ; tester les flèches de pistes lorsqu'il y a débordement.
4. Lancer un stream Twitch, changer de page via le mixeur et revenir : vérifier que le stream est toujours en cours. Tester aussi le mode Low Latency.

Tests locaux exécutés avec Node.js : 5 691 assertions gestes/volume, 34 852 assertions swipe, 41 contrôles latence et 9 652 assertions placement/filtres. Il s'agit de tests de logique et non de tests QML/Wayland/Qt/PipeWire réels ; Quickshell et qmllint ne sont pas disponibles ici. Les tests de swipe et de geste sont inclus dans le ZIP.

## Retour arrière

Arrêter EdgeDeck, puis :

```bash
cp .backup-v022/core/Swipe.js core/
cp .backup-v022/studio/StudioWindow.qml studio/
cp .backup-v022/widgets/{AudioMixer,WidgetHost}.qml widgets/
./launch.sh
```

`studio.ini` peut rester en place, il est ignoré par la version précédente.

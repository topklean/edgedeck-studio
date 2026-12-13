# EdgeDeck Studio v0.2.14 — Correction du zoom à la molette

La v0.2.13 filtre les événements via `WheelHandler` et `PointerDevice.Mouse` avant le traitement du zoom. Le symptôme signalé est l’absence de zoom avec tous les raccourcis alors que le défilement ordinaire fonctionne. La cause exacte sur le poste n’a pas été reproduite.

## Correctif

- Zone `MouseArea` au-dessus de Studio, sans capture des boutons de souris, avec `onWheel`.
- Lecture directe des modificateurs de chaque événement et acceptation uniquement si la combinaison et le delta correspondent.
- Prise en charge des deltas angulaires, deltas pixel et de l’axe horizontal lorsque Maj remappe la molette.
- Accumulation des deltas fractionnaires, réinitialisée après 650 ms d’inactivité, changement de raccourci ou défilement non reconnu.
- Aucun changement des valeurs sauvegardées dans `studio.ini`, du dashboard ou de Niri.
- Limites 75–200 %, pas de 10 points. Ctrl + molette reste le raccourci initial.

## Installation du correctif

Arrêter EdgeDeck. Depuis le répertoire v0.2.13 :

```bash
mkdir -p .backup-v0213/studio
cp studio/{StudioWindow,GlobalSettings}.qml .backup-v0213/studio/
unzip -o ~/Downloads/edgedeck-studio-v0.2.14-wheel-event-fix.zip
./launch.sh
```

Retour arrière, EdgeDeck arrêté : `cp .backup-v0213/studio/*.qml studio/`.

## Diagnostic si nécessaire

```bash
EDGE_STUDIO_WHEEL_DEBUG=1 EDGE_STUDIO_OPEN=1 ./launch.sh 2>&1 | grep --line-buffered -F '[EdgeDeck wheel]'
```

Tester au centre de Studio, menu déroulant fermé, zoom à 125 %, raccourci Ctrl sélectionné. Faire un cran sans Ctrl puis un cran avec Ctrl dans les deux sens. `handled=false` sans Ctrl, `handled=true` avec Ctrl et variation de `zoom` pour un cran de 120 unités sont attendus. La trace contient uniquement les modificateurs, deltas et niveaux de zoom. Si aucune ligne n’apparaît alors que le défilement fonctionne, le gestionnaire n’a pas reçu l’événement. Un menu popup ou une combinaison interceptée par Niri peut aussi empêcher la réception.

## Validation

61 tests Python et 12 scripts JavaScript exécutés avec succès, dont 1 747 assertions de routage, calcul et raccordement statique du zoom. Aucun test graphique Qt/Quickshell/Wayland possible dans cet environnement : la réception effective des événements doit être vérifiée sur le poste.

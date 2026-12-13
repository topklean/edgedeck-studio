# EdgeDeck Studio v0.2.13 — Wheel Zoom Shortcut

## Utilisation

Dans Studio : **Réglages globaux → Apparence → Raccourci zoom**.

- Ctrl + molette (défaut), Maj + molette, Alt + molette, Super + molette, Ctrl + Maj + molette, Ctrl + Alt + molette ou Désactivé.
- Molette verticale vers le haut : +10 points de zoom par cran ; vers le bas : −10 points. Limites 75–200 %. Les événements de molette fractionnaires sont cumulés pendant le geste.
- Sans le modificateur choisi, le comportement normal de la molette reste disponible. Le raccourci est conçu pour la fenêtre Studio, pas le dashboard tactile. Les onglets suivent le zoom existant.
- La préférence `zoomWheelModifier` est stockée dans la section `[Studio]` du fichier `studio.ini`, à côté du zoom. Les configurations existantes utilisent Ctrl par défaut ; le layout `dashboard.json` n'est pas modifié par cette fonction. La réinitialisation globale restaure Ctrl et 125 %.
- Les événements interceptés par le compositeur (en particulier Super + molette) ne peuvent pas parvenir à Studio. Choisir Ctrl ou une autre combinaison libre. Le raccourci vise la molette physique ; les gestes de touchpad et les popups modales ne sont pas garantis.

## Correctif pour la v0.2.12

Arrêter EdgeDeck. Depuis le répertoire de l'application :

```bash
mkdir -p .backup-v0212/studio
cp studio/{StudioWindow,GlobalSettings}.qml .backup-v0212/studio/
unzip -o ~/Downloads/edgedeck-studio-v0.2.13-wheel-zoom-fix.zip
./launch.sh
```

Deux fichiers QML remplacés, aucune dépendance nouvelle. Pour revenir en arrière après avoir arrêté EdgeDeck :

```bash
cp .backup-v0212/studio/*.qml studio/
./launch.sh
```

L'archive complète est aussi disponible, avec les tests et la documentation.

## Validation

61 tests Python, 12 scripts JavaScript dont 960 nouvelles assertions sur les fonctions réelles de zoom (extraites du QML), les bornes, les crans fractionnaires, les préférences et le raccordement statique. Qt/Quickshell n'est pas installé dans l'environnement de test : la réception réelle des événements, le rendu et la persistance QSettings doivent être vérifiés sur le poste. Recette : essayer chaque combinaison, la molette sans modificateur, la désactivation, le zoom sur les deux onglets puis relancer Studio pour vérifier la préférence.

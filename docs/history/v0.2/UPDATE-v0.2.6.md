# v0.2.6 — Monitoring Preset & Live Preview

La v0.2.5 avait les styles de monitoring mais pas de modèle prêt à l’emploi, et le centre de Studio était uniquement schématique. Cette version ajoute le modèle et le rendu des widgets de monitoring dans Studio, sans dupliquer les processus de collecte ni les lecteurs Twitch.

## Installation

Arrêter EdgeDeck. Sauvegarder la configuration (notamment pour un retour à v0.2.5) :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.json" "$cfg/dashboard.pre-v026.json"
# Depuis le parent du dossier de la v0.2.5 :
unzip ~/Downloads/edgedeck-studio-v0.2.6.zip
cd edgedeck-studio-v0.2.6
EDGE_STUDIO_OPEN=1 ./launch.sh
```

Cliquer sur `+ Exemple Monitoring` dans la colonne Pages. Les pages existantes restent intactes. Voir README.md pour le détail des widgets et des propriétés. Aucun paquet supplémentaire.

## Vérification

- Vérifier les quatre anneaux, les quatre panneaux de la ligne du bas et le panneau de températures en haut à droite.
- Attendre quelques échantillons pour voir apparaître les courbes ; les données matérielles absentes sont signalées.
- Cliquer sur un anneau, choisir Barre horizontale, activer la simulation dans les propriétés, déplacer son curseur. L'aperçu simulé évolue ; le dashboard continue de présenter la vraie mesure.
- Vérifier que la page et ses styles sont conservés au redémarrage, ainsi que l'ancienne configuration et les widgets Twitch/audio.

Tests automatisés : `python3 -m unittest discover -s tests -p 'test_*.py'` et `for test in tests/test_*.js; do node "$test" || break; done`. Le rendu QML et les gestes Niri/PipeWire n'ont pas été exécutés dans le conteneur de préparation ; une recette sur l'écran réel reste nécessaire.

## Retour arrière

Quitter v0.2.6. Les trois nouveaux types de panneaux ne sont pas reconnus par v0.2.5. Sauvegarder le JSON v0.2.6 puis restaurer le JSON pré-v0.2.6 avant de relancer v0.2.5 :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.json" "$cfg/dashboard.v026.json"
cp -a "$cfg/dashboard.pre-v026.json" "$cfg/dashboard.json"
```

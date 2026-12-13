# EdgeDeck Studio v0.2.10 — Global Settings & Circular Swipe

## Installation

Fermer l'ancienne instance. Depuis le dossier parent :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.json" "$cfg/dashboard.pre-v0210.json"
if [ -f "$cfg/studio.ini" ]; then cp -a "$cfg/studio.ini" "$cfg/studio.pre-v0210.ini"; fi
unzip ~/Downloads/edgedeck-studio-v0.2.10.zip
cd edgedeck-studio-v0.2.10
EDGE_STUDIO_OPEN=1 ./launch.sh
```

L'archive est complète. Aucune nouvelle dépendance. Si une autre variable EDGE_OUTPUT ou EDGE_STUDIO_OUTPUT était nécessaire auparavant, la conserver. Dans Studio, cliquer sur Réglages globaux en haut.

## Réglages

| Réglage | Plage | Défaut |
|---|---|---|
| Seuil de swipe | 5–90 % | 25 % |
| Navigation circulaire | Oui / Non | Non |
| Bouton Vue monde | Oui / Non | Oui |
| Geste trois doigts | Oui / Non | Oui |
| Seuil trois doigts | 12–120 pixels logiques | 32 |
| Durée des animations | 0–200 % | 100 % |
| Bande supérieure invisible | 0–40 pixels logiques | 18 |
| Indicateurs de page | Oui / Non | Non |
| Thème | 8 thèmes existants | EdgeDeck Original (nouvelle config) |
| Zoom Studio | 75–200 % | 125 % (nouvelle config) |

Le zoom reste dans `studio.ini` et le thème dans `dashboard.json`, comme avant. Les autres paramètres sont stockés sous `globalSettings` dans le même `dashboard.json`, sans changer schemaVersion 1. Les anciens fichiers restent lisibles. Un reset confirmé restaure les réglages, le thème et le zoom uniquement. Aucune page ni widget n'est supprimé.

La navigation circulaire fonctionne dans les deux sens, y compris via le menu tray et IPC Suivant/Précédent. Les déplacements de pages dans Studio restent non circulaires. Avec une seule page, aucun swipe de navigation n'est effectué. Chaque widget garde sa propre instance ; l'index virtuel est ramené à son index réel à la fin de la transition, sans dupliquer les lecteurs. Les règles de lecture des streams sont inchangées. Si le réglage de boucle est modifié au cours d'une transition, celle-ci est interrompue et la page active est recentrée. Une commande externe pendant une animation repart aussi de la page active. Si le bouton et les trois doigts sont désactivés, le menu tray et `./overview.sh` restent disponibles.

## Recette sur le XENEON EDGE

1. Ouvrir Studio puis Réglages globaux. Modifier le seuil à 15 % avec le clavier, valider par Entrée. Sur 2560 pixels pleine largeur, le seuil est 384 pixels physiques.
2. Activer la navigation circulaire. Depuis la dernière page, glisser vers la gauche et vérifier que la première apparaît pendant le mouvement. Faire l'inverse depuis la première.
3. Tester un geste sous le seuil, puis au-dessus, avec deux pages et plusieurs pages. Tester depuis un chat et depuis un fader ; les mouvements verticaux doivent rester fonctionnels.
4. Masquer le bouton Overview, puis ouvrir via trois doigts et `./overview.sh`. Désactiver le geste et vérifier l'accès IPC.
5. Tester une durée d'animation de 0 %, puis 50 %. Le suivi du doigt doit rester direct.
6. Activer les indicateurs, changer le thème et le zoom, redémarrer EdgeDeck. Vérifier la persistance des paramètres et le maintien de la lecture Twitch en arrière-plan.

## Validation

- 61 tests Python et 11 scripts JavaScript (347 371 nouvelles assertions dans `test_global_settings.js`). Les nouveaux tests couvrent les valeurs limites, la migration JSON, le modèle Monitoring, les trajectoires des pages de 1 à 32, les seuils personnalisés, et les fonctions QML de navigation exécutées dans un harnais JavaScript avec doubles de modèles et d'animation.
- Aucun Quickshell, qmllint, PySide6 ou écran tactile réel disponible dans le conteneur : pas de recette graphique ni de validation complète du chargement QML. Les assertions portent sur la logique, pas sur le nombre d'interactions réelles testées.

## Retour arrière

Fermer la v0.2.10 avant de restaurer les fichiers (attention : la restauration efface les changements de configuration effectués après la sauvegarde).

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
cp -a "$cfg/dashboard.pre-v0210.json" "$cfg/dashboard.json"
if [ -f "$cfg/studio.pre-v0210.ini" ]; then cp -a "$cfg/studio.pre-v0210.ini" "$cfg/studio.ini"; fi
```

Relancer l'ancien dossier v0.2.9. Ne jamais lancer les deux versions simultanément sur le même fichier dashboard.json.

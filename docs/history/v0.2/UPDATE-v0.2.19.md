# EdgeDeck Studio v0.2.19 — Chat Resume Live

Le composant commun `core/ChatGesture.qml` affiche un bouton « ↓ Reprendre le direct (N) » en surimpression en bas du chat si le suivi automatique est suspendu et que des messages ont été reçus depuis la pause. La couleur d'accent du thème est utilisée. Le compteur est limité à 999+ à l'affichage. Le bouton n'altère pas la taille du chat.

- Un clic réactive le suivi et rejoint le dernier message.
- Revenir en bas manuellement reprend le suivi et remet le compteur à zéro.
- Changer de chaîne, remplacer ou vider le modèle réinitialise le suivi.
- Le signal rowsInserted compte les insertions, même lorsque la suppression des anciennes lignes maintient le nombre de messages à 100. Le bouton est masqué pendant le panneau de copie et si le chat n'est pas visible. Il est également masqué si le widget est trop petit pour l'afficher.
- Les gestes, liens, badges, copie, proportions des emotes et le correctif des onglets `contentHeight: availableHeight` sont conservés.

## Installation du correctif depuis la v0.2.18

Arrêter EdgeDeck. Dans son dossier :

```bash
cp core/ChatGesture.qml core/ChatGesture.qml.pre-v0219
unzip -o ~/Downloads/edgedeck-studio-v0.2.19-chat-resume-fix.zip
./launch.sh
```

Retour arrière : arrêter EdgeDeck, restaurer `core/ChatGesture.qml.pre-v0219` vers `core/ChatGesture.qml`, puis relancer.

## Recette sur le poste

1. Ouvrir un chat Twitch actif et attendre plusieurs messages : le bouton reste invisible tant que le chat suit le direct.
2. Remonter dans l'historique avec la molette ou un geste vertical. Le bouton reste invisible jusqu'à l'arrivée d'un nouveau message.
3. Attendre de nouveaux messages ; vérifier le compteur, y compris au-delà de 100 messages dans la session. Vérifier que la position n'est pas ramenée de force en bas (les messages les plus anciens peuvent être évincés par la limite existante de 100 lignes).
4. Toucher le bouton : le dernier message doit apparaître et le bouton disparaître. Vérifier le retour manuel en bas et le changement de chaîne.
5. Vérifier les trois variantes du chat, les liens, l'appui long pour copier et le swipe à côté du bouton.

Validation disponible : 2 138 assertions nouvelles sur les fonctions JavaScript réelles du QML exécutées avec une vue simulée et les raccordements statiques ; 16 scripts JavaScript et 61 tests Python réussis. Aucune exécution QML/Wayland réelle dans cet environnement.

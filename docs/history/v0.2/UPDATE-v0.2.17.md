# v0.2.17 - Chat Links & Selection

Mise a jour cumulative depuis la v0.2.16. Le correctif `contentHeight: availableHeight` est inclus dans `studio/StudioWindow.qml`.

## Utilisation

- Dans les chats independant, statistiques Twitch et favoris Twitch, les liens HTTP/HTTPS et `www.` sont soulignes dans la couleur d'accent. Clic court ou appui court sur un lien : navigateur par defaut. Pas de previsualisation ou de requete HTTP automatique sur un lien de chat.
- Clic droit ou appui long sur un message : panneau de selection avec le texte original. Glisser sur les caracteres, puis Copier la selection (ou Ctrl+C). Tout copier copie uniquement le corps du message, noms d'emotes inclus. Fermer, Echap ou clic exterieur ferme le panneau.
- Hors du panneau, les gestes horizontaux et verticaux existants sont conserves. Un geste reconnu comme swipe n'ouvre pas le lien.
- Le panneau contient un instantane d'un seul message, pas une selection traversant plusieurs messages. Il ne modifie pas le chat ni le stream. Les badges et emotes sont conserves dans le chat normal.

## Installation du correctif

Arreter EdgeDeck. Dans le dossier v0.2.16 :

```bash
mkdir -p .backup-v0216/{core,pages,widgets,studio}
cp core/{ChatIcons.js,ChatGesture.qml,ChatMessageContent.qml} .backup-v0216/core/
cp pages/{FavoritesPage,TwitchPage}.qml .backup-v0216/pages/
cp widgets/ChatWidget.qml .backup-v0216/widgets/
cp studio/StudioWindow.qml .backup-v0216/studio/
unzip -o ~/Downloads/edgedeck-studio-v0.2.17-chat-links-fix.zip
./launch.sh
```

Retour arriere : arreter EdgeDeck, recopier les fichiers de .backup-v0216 dans leurs dossiers respectifs, relancer. Aucune modification du JSON ou de studio.ini, aucun nouveau paquet ni scope OAuth.

## Verification

126 assertions du nouveau test JavaScript, 14 scripts JS au total et 61 tests Python. Le test de geometrie des onglets controle la presence du correctif. Les tests de liens verifient l'encodage exact des parametres, la ponctuation, la validation HTTP(S), le rendu des emotes et le raccordement statique aux trois widgets. Le runtime Quickshell/Qt Wayland et la copie reelle dans le presse-papiers n'ont pas ete testes dans cet environnement.

Recette sur poste : envoyer un lien de test dans un chat, verifier l'ouverture et ses parametres, ouvrir le panneau par clic droit et appui long, copier une sous-chaine vers un editeur, puis essayer un swipe horizontal et vertical commencant sur un lien. Verifier que la lecture Twitch continue et que les onglets ne sont plus coupes.

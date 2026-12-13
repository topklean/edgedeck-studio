# v0.2.18 - Emote Aspect Ratio

Dans les trois chats, le rendu StyledText forcait les images d'emotes a une taille carree. Desormais les dimensions d'origine sont lues dans sourceSize des sondes Image deja presentes. Le calcul applique un facteur d'echelle commun, avec la hauteur habituelle (1,55 fois la police, bornee entre 12 et 64 px logiques) et une limite de largeur adaptee au chat. L'arrondi final est au pixel. En cas d'image non chargee ou de taille invalide, le nom de l'emote reste affiche. Les badges restent inchanges. Le texte, les liens cliquables, la copie et les gestes ne sont pas modifies. Le correctif des onglets `contentHeight: availableHeight` est conserve dans l'archive complete.

## Correctif pour v0.2.17

Arreter EdgeDeck, puis dans le dossier courant :

```bash
mkdir -p .backup-v0217/core
cp core/{ChatIcons.js,ChatMessageContent.qml} .backup-v0217/core/
unzip -o ~/Downloads/edgedeck-studio-v0.2.18-emote-aspect-fix.zip
./launch.sh
```

Retour arriere : arreter EdgeDeck, `cp .backup-v0217/core/* core/`, puis relancer.

Aucune migration ni nouvelle dependance. L'archive complete contient egalement les tests mis a jour.

## Validation

61 tests Python, 15 scripts JavaScript dont 9634 assertions de geometrie, rendu HTML, cas invalides et raccordement statique. Le rendu Qt/Quickshell reel reste a valider sur le poste, notamment les emotes rectangulaires avec les differents niveaux de taille du texte et dans les chats etroits.

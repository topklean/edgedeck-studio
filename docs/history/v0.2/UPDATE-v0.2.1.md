# EdgeDeck Studio v0.2.1 - swipe et lecture Twitch en fond

Correctif pour Studio v0.2.0, incluant la correction de syntaxe precedente de shell.qml.

1. Arreter EdgeDeck. Depuis le dossier de l'application, sauvegarder shell.qml, pages/FavoritesPage.qml, pages/VideoPage.qml et widgets/WidgetHost.qml.
2. Extraire cette archive dans ce meme dossier, puis ./launch.sh.
3. Creer au moins deux pages dans Studio. Glisser sur les espaces non interactifs, la video ou la bande invisible en haut (18 unites QML, environ 36 px physiques sur le XENEON EDGE). Les controles, listes, mixeur et separateur restent independants.
4. Relacher a moins de 25 % de la largeur: retour a la page initiale. A partir de 25 %: passage a la page adjacente. Un swipe ne saute pas plusieurs pages. Les extremites ne bouclent pas. Animation de fin de 140 a 250 ms; aucun filtrage du mouvement pendant le drag apres verrouillage de l'axe horizontal.
5. Demarrer un live Twitch et changer de page pendant la lecture, puis revenir. Le son reste actif si non coupe, le chat et le lecteur restent vivants. Tester aussi le changement de page pendant la recherche du flux. Aucun redemarrage du stream au retour. Pour arreter le stream, revenir et utiliser le bouton Arret, ou supprimer le widget/quitter l'application. Les videos locales gardent leur pause en quittant la page.

Le flux continue a consommer du reseau et des ressources de decodage en fond. Le moteur ne recree pas les delegates lors de la navigation. Les autres modifications structurelles (suppression du widget, rechargement complet) peuvent arreter le lecteur. Les parametres et fichiers JSON ne sont pas modifies par l'installation.

Tests: `node tests/test_swipe.js` (Node.js facultatif, pas necessaire au lancement). Validation logique uniquement; Quickshell/Wayland, les gestes physiques et la lecture HLS en fond doivent etre testes sur la machine cible.

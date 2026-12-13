# v0.2.12 - Zoom des onglets Studio

- Les libelles des deux onglets suivent le zoom existant (15 px a 100 %, 30 px a 200 %).
- La hauteur, la largeur preferee et le soulignement suivent le meme facteur. La largeur peut diminuer si la fenetre manque de place.
- Les onglets restent fixes en haut pendant le defilement. Les autres commandes de l'en-tete gardent leur taille.
- Aucun changement des layouts, de la configuration persistante ou des dependances.

Correctif seul : arreter EdgeDeck, sauvegarder studio/StudioWindow.qml, extraire le ZIP correctif a la racine de la v0.2.11, puis relancer ./launch.sh.
Retour arriere : restaurer la copie du fichier QML.

Tests : controles statiques du raccordement du zoom et tests de regression. Rendu QML reel non teste dans cet environnement.

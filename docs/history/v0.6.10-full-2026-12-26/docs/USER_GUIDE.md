# Guide utilisateur — EdgeDeck Studio

Ce guide décrit la référence 0.6.9, acceptée après recette fonctionnelle R01–R10 et dérogation QA limitée au lot 1 (voir [DEV_STATE](../DEV_STATE.md)). Pour l'inventaire exhaustif et les limites, consulter [FUNCTIONALITIES](FUNCTIONALITIES.md). Les instructions historiques sont conservées dans [README_LEGACY](history/README_LEGACY.md).

## 1. Démarrage

Suivre [INSTALLATION](INSTALLATION.md), adapter les sorties de l'écran tactile et de Studio, puis lancer `./launch.sh`. Ouvrir Studio avec `./studio.sh`. Une configuration neuve comporte une page vide. Les paramètres sont sauvegardés localement ; voir [CONFIGURATION](CONFIGURATION.md) avant toute modification manuelle ou restauration.

## 2. Composer son dashboard dans Studio

- **Pages et widgets** : créer ou nommer une page, ajouter un widget depuis le catalogue, sélectionner le widget et régler sa géométrie et ses propriétés dans l'inspecteur. Entrée ou Tab valide une saisie numérique ; Échap l'annule. Suppr cible le widget ou la page sélectionnée, hors champ texte. La dernière page est protégée.
- **Réglages globaux** : thèmes, styles des commandes, widgets, icônes, audio, réglettes, navigation, Overview et interface Studio. Le zoom de Studio est réglable de 75 à 200 %, Ctrl + molette par défaut.
- **Tiroir** : choisir le contenu, la coque et les pistes audio ou désactiver le tiroir.
- **Comptes** : gérer l'autorisation Twitch existante. Ne jamais copier les jetons dans un ticket, une capture ou le dépôt.

Les aperçus Studio restent passifs : ils ne démarrent pas la lecture ni une collecte superflue. Le thème du dashboard et celui de Studio sont indépendants par défaut ; l'option de suivi permet de les synchroniser.

## 3. Naviguer et ouvrir le tiroir

Balayer horizontalement le dashboard pour changer de page. La navigation circulaire est optionnelle. L'Overview s'ouvre par geste à trois doigts, bouton si activé ou `./overview.sh` ; il permet de sélectionner et réorganiser les pages. Un appui long immobile sélectionne une cible à supprimer. La confirmation ordinaire est active par défaut ; les confirmations sensibles restent obligatoires.

Glisser depuis le haut vers le bas ou toucher la poignée pour ouvrir le tiroir global. Fermer par geste inverse, ×, toucher extérieur ou Échap. Dans la zone supérieure du chat Twitch, le geste réservé aux favoris ouvre sa grille d'avatars ; le tiroir global reste accessible ailleurs.

## 4. Audio et multimédia

Le mixeur PipeWire contrôle le volume et le mute par piste. Appui prolongé de 450 ms sur le nom pour réordonner ; les pistes et leur ordre peuvent être configurés indépendamment entre mixeur de page et tiroir. Largeur Auto ou 70–150 px logiques. Le balayage horizontal navigue sur les pages, fait défiler les pistes dans le tiroir. Les pistes AUX/multicanales incompatibles restent contrôlables mais sans mesure de crête. Les vumètres utilisent les mesures mono ou FL/FR compatibles.

Pour Twitch et la vidéo locale, choisir la sortie audio existante dans l'inspecteur Studio ; aucune sortie virtuelle n'est créée. Voir [AUDIO_ROUTING](AUDIO_ROUTING.md). Les widgets MPRIS contrôlent les lecteurs externes ; le widget vidéo locale utilise Qt Multimedia. La vidéo locale se met en pause hors page, tandis que le lecteur Twitch poursuit sa lecture.

## 5. Twitch : lecture et chat

Ajouter le widget historique Twitch Favoris (lecteur + chat). Choisir une chaîne, toucher la vidéo pour afficher la barre de commandes, régler qualité et zoom/pan/pinch. Les profils Stable (HLS direct), Low et Ultra (relais Streamlink avec repli possible) s'appliquent au lancement suivant ; aucun gain de latence n'est garanti. En cas de coupure, comparer avec Stable. La roue crantée ouvre les statistiques défilables ; déplacer leur titre et fermer sans interrompre la lecture.

Au démarrage, le dernier direct mémorisé encore en ligne est repris, sinon le premier favori confirmé en direct dans l'ordre enregistré. Sans direct confirmé, sélectionner manuellement. Un changement de page ou une action manuelle annule la reprise en attente. Tirer depuis le haut du chat pour accéder aux avatars, sélectionner une chaîne pour refermer la grille.

Le chat est interactif sur sa propre chaîne avec le compte connecté ; les autres chats restent en lecture seule. Le champ et le clavier AZERTY permettent une saisie explicite ; les réactions sont des réponses, pas une API de réactions native. Aucun envoi automatique.

## 6. Twitch : favoris et groupes

Le widget **Favoris Twitch · liste** est disponible dans Studio → Pages et widgets → Twitch. Il partage ses favoris avec le lecteur historique, à conserver. Plusieurs instances du widget liste sont possibles. Un clic sur un direct confirmé utilise le lecteur existant ; consulter la liste ou importer les suivis ne lance pas un flux automatiquement.

**Fonctions introduites en 0.6.9** :

- Dans le widget, **⋯** ouvre les préférences : recherche, statut, classement manuel/alphabétique/audience/direct et affichage liste/grille. Les groupes sont repliables. Hors ligne ou statut inconnu, ouvrir le profil minimal sans démarrage de lecture.
- **Éditer**, puis **⋯**, ouvre les commandes de groupes et de favoris : créer, renommer, réordonner, supprimer un groupe, ajouter/importer, déplacer ou retirer une sélection. Toucher une ligne en édition la sélectionne. Le glisser-déposer avec poignée ↕ exige le tri manuel sans recherche. Les boutons de réorganisation restent disponibles.
- Dans Studio → Pages et widgets → sélectionner la liste → **Favoris Twitch — présentation**, régler la police (12–32 px), le mode, le classement, le statut, la recherche et les replis. Ces préférences restent propres à chaque widget.
- **Gérer les favoris Twitch** dans la barre Pages et widgets ou l'inspecteur ouvre le gestionnaire global depuis Studio. Groupes, ordre, favoris et exclusions sont partagés ; l'édition ne déclenche pas le lecteur.

L'import des chaînes suivies est manuel, nécessite un compte autorisé avec la permission adaptée et ajoute les nouveaux favoris sans effacer les anciens. Supprimer un groupe transfère ses chaînes vers **Non classés**, sans exclusion. Retirer un favori est local et ne désabonne pas sur Twitch ; un retrait ne stoppe pas le lecteur actif.

## 7. Monitoring, personnalisation et assistance

Ajouter les métriques et widgets voulus depuis le catalogue, ou créer une page d'exemple Monitoring sans écraser les autres. Les données disponibles dépendent du matériel, des services et des outils installés ; une donnée absente ne doit pas être interprétée comme zéro. Voir le [catalogue](FUNCTIONALITIES.md#annexe-a--catalogue-des-widgets).

Pour un problème, relever la version et le commit, le thème, la taille du widget et la procédure de reproduction. Consulter [TROUBLESHOOTING](TROUBLESHOOTING.md) et [QA](QA.md). Ne pas partager les journaux bruts, URLs signées, jetons ou données personnelles. Le statut de qualification réel est dans [DEV_STATE](../DEV_STATE.md).

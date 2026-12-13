# EdgeDeck Studio v0.2.8 — Twitch Chat Icons

## Installation

Arrêter EdgeDeck v0.2.7, puis extraire l'archive complète dans son dossier parent :

```bash
unzip ~/Downloads/edgedeck-studio-v0.2.8.zip
cd edgedeck-studio-v0.2.8
./launch.sh
```

La configuration reste au même emplacement. Aucun changement de schéma du dashboard ni de jeton OAuth. Pour revenir en arrière, arrêter v0.2.8 puis relancer le dossier v0.2.7.

## Comportement

- Chat Twitch indépendant, Twitch statistiques + chat, Twitch favoris stream + chat : même composant QML de rendu des messages.
- Emotes Twitch globales et de chaîne : image statique officielle de l'emote à partir de son identifiant EventSub (pas de remplacement approximatif par nom).
- Badges : modérateur, VIP, abonné, broadcaster, Bits, staff, etc., selon les badges réellement reçus et disponibles dans les catalogues Helix. La version personnalisée de la chaîne est prioritaire.
- Les badges de l'autre chaîne lors d'un Shared Chat ne sont pas substitués aux badges de la chaîne affichée.
- Emoji Unicode conservés ; l'animation GIF, les Cheermotes et les emotes tierces (7TV, BTTV, FFZ) ne sont pas intégrés dans cette version.
- Texte et URL filtrés : HTML du chat échappé, seules les URL CDN Twitch au format attendu sont utilisées pour les images. Les noms d'emotes sont conservés pendant le chargement et en cas d'échec du préchargement. Les badges non résolus ou non chargés sont omis.
- Le chargement des images est asynchrone côté QML. Les catalogues de badges sont récupérés avant la connexion WebSocket, avec deux requêtes Helix au maximum par cache froid et un timeout de 3 secondes par requête (timeout réseau, pas garantie de durée totale). Les catalogues sont réutilisés lors des reconnexions pendant une heure, puis rechargés ; en cas d'erreur, ils sont réessayés à la reconnexion après 60 secondes. Les nouvelles versions de badges apparues pendant une connexion longue peuvent attendre une reconnexion.
- Pas de requête Helix par message. Les images sont demandées au CDN Twitch sans jeton OAuth. Aucun token n'est exposé au composant d'affichage.
- Conservation de la navigation horizontale et du scroll vertical ; le suivi du bas du chat est pris en compte lors des changements de hauteur des messages. Aucun changement de lecteur vidéo.

## Validation

61 tests Python réussis (`python3 -m unittest discover -s tests -p 'test_*.py'`), dont 13 nouveaux tests de métadonnées et cache. Neuf scripts JavaScript réussis, dont 37 assertions spécifiques au rendu des emotes et au raccordement des trois chats. La validation QML réelle, les appels Twitch authentifiés et le rendu des images sur Niri restent à tester sur la machine utilisateur (Quickshell et qmllint non disponibles dans l'environnement de construction).

Références : https://dev.twitch.tv/docs/chat/send-receive-messages/ ; https://dev.twitch.tv/docs/api/reference/chat ; https://dev.twitch.tv/docs/eventsub/reference/chat ; https://doc.qt.io/qt-6/qml-qtquick-text.html .

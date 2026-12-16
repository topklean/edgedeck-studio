# Dépannage

## Dashboard vide après changement de branche

Un `dashboard.json` de schéma 1 peut être lisible mais contenir un widget absent du catalogue courant (par exemple `audio_waveform`, uniquement sur la branche Waveform). Dans ce cas, le validateur rejette le layout, affiche une page vide et suspend la sauvegarde. Ne pas cliquer sur Réinitialiser, ne pas recréer les widgets et ne pas remplacer l'original par un ancien backup sans diagnostic.

Arrêter EdgeDeck. Lire le JSON pour vérifier les types et le nombre de pages/widgets, en particulier le type `audio_waveform`. Pour la seule recette 0.6.9 hors Waveform, préparer un dossier privé neuf : copier le JSON en écartant uniquement les entrées `widgets` de type `audio_waveform`, copier `studio.ini` voisin, puis lancer `EDGE_STUDIO_CONFIG=/chemin/absolu/vers/copie EDGE_STUDIO_OPEN=1 ./launch.sh`. Conserver l'original et les réglages Waveform ; ne pas filtrer d'autres types automatiquement. Si le layout reste vide, arrêter et diagnostiquer la validation. Le dossier de recette n'isole pas `favorites.json` ni `audio.ini` legacy : sauvegarder ces fichiers avant toute mutation de recette, sans copier ni partager les secrets. Voir [configuration](CONFIGURATION.md) et [recette](QA.md).

## v0.6.3.0 · Prototype Twitch faible latence

Dans les statistiques vidéo, vérifier « Transport ». Streamlink · 2 segments indique le relais. HLS direct · repli indique un échec du relais. Le débit vers Qt mesure les octets transmis localement sur des intervalles d’au moins deux secondes. Il ne mesure pas la capacité réseau. Les journaux de chronométrage indiquent transport=streamlink, fallback ou direct.

Le contrôleur invalide la génération avant l’arrêt du processus. Un changement de chaîne ou de qualité repart du profil choisi. Une erreur, une sortie du relais ou 15 s sans image après affectation de la source déclenchent un seul passage en HLS direct pour cette lecture. La résolution garde son délai de 35 s. Les reprises du lecteur direct restent bornées. Passer sur une autre page ne coupe pas le live.

## v0.6.2.5 · Attente de la première image

Pendant l’attente de la première image, waiting_video relève toutes les cinq secondes le statut Qt, le tampon, la position, les pistes, le compteur de signaux vidéo et les dimensions du récepteur. video_received clôt la mesure. Une taille connue ne garantit pas la réception d’une image. Les durées de démarrage ne mesurent pas la latence du direct.

## v0.6.2.4 · Diagnostic Twitch

Comparer la même chaîne à qualité fixe. Recherche mesure la résolution du flux par Streamlink. Connexion mesure le délai de la source à la première image reçue. Le total couvre la tentative en cours depuis le début de la recherche. Pour le retard sur le direct, comparer le même événement à un autre lecteur. Le démarrage et le retard sont deux mesures distinctes.

Les FPS reçues comptent les signaux du récepteur vidéo Qt. La seconde valeur est la cadence nominale. Le tampon est un pourcentage Qt. Le débit déclaré décrit la vidéo. Les dimensions de rendu précèdent le découpage du zoom. La fenêtre Qt et la zone vidéo sont mesurées en pixels logiques. L’identifiant local est le wid. La session de jeu Twitch, la latence diffuseur, les pertes, le débit réseau et la bande passante restent n/d faute de mesure fiable.

Avec ./launch.sh et sed compatible -uE, un filtre stderr commun retire les ouvertures HTTP(S) de segments HLS et masque les URL des diagnostics FFmpeg reconnus. Les erreurs et les lignes [EdgeDeck latency] restent visibles. Le lancement direct de Quickshell contourne le filtre. Ne jamais transmettre de journaux bruts ou de liens signés.

| Symptôme | Vérification non destructive |
|---|---|
| `Type StudioWindow unavailable` / `AccountSettings` / `implicitWidth` | Vérifier `cat VERSION` et le correctif `Dialog.contentWidth: 350` de v0.5.10 ; relever la première cause QML complète |
| `RoutedAudioOutput.qml: Non-existent attached object` | Régression v0.5.17 : import QtQml manquant pour Component. Utiliser v0.5.17.1 ; lancer `python3 scripts/test-qml.py components`, puis vérifier le démarrage. |
| Quickshell absent ou incompatibilité Qt | Vérifier `command -v quickshell`, versions installées et logs ; ne pas rétrograder au hasard |
| Vumètre AUX/multicanal absent | Garde volontaire v0.5.1 ; vérifier la carte de canaux. Le volume reste utilisable |
| Dashboard illisible | Préserver le JSON original, ne pas écraser automatiquement ; sauvegarder avant toute restauration |
| Twitch non autorisé | Inspecter Comptes et permissions ; ne pas exposer les jetons ou URLs signées ; pas de réautorisation automatique |
| Sortie Qt inattendue | `audioOutputs` IPC : vérifier état et ID sélectionné, comparer `wpctl status` ; `audioReset` par cible `widget:<wid>` revient au défaut ; rôle ambigu refusé. `unavailable-muted` indique une cible explicite perdue. Voir [routage](AUDIO_ROUTING.md). |
| Audio absent | `wpctl status`, `pw-dump` (sorties locales à expurger avant partage), vérifier périphérique par défaut et volume ; aucun changement système automatique |

Reproduire avec la version et la configuration identifiées. Voir [installation/rollback](INSTALLATION.md) et [recette](QA.md).

Pour le routage, consulter le [diagnostic historique du bus contourné](images/architecture/history/07-contournement-media.svg) et le [graphe natif rapporté](images/architecture/17-routage-natif-confirme.svg). Les anciens recâblages manuels ne sont pas une consigne de modifier QPWGraph aujourd’hui.

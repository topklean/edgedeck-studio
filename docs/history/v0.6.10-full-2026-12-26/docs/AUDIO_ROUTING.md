# Routage audio — état actuel

v0.5.17.6 : le changement de rendu du mixeur et les mesures FL/FR ne modifient pas le routage, les bus ou les commandes Qt. Les entrées techniques de mesure restent exclues du catalogue. Voir [détail](images/architecture/31-vumetre-stereo-detail.svg) et [recette](QA.md).

## Objectif utilisateur

Chaque lecteur intégré EdgeDeck doit produire son propre flux et sélectionner indépendamment une sortie déjà présente dans PipeWire : Twitch → `medias`, futur lecteur de musique → `music`, futur YouTube → sortie choisie. EdgeDeck ne crée, ne supprime, ne renomme ni ne configure de bus virtuels. QPWGraph, WirePlumber et l'utilisateur restent responsables du mixage, de l'écoute et de la capture. Les bus `medias` et `medias_headphones` restent distincts ; aucune modification du défaut système ou du profil Pro Audio.

![Séparation du mixage et de l’écoute dans l’infrastructure externe](images/architecture/09-mixage-ecoute.svg)

![Objectif : une destination existante pour chaque lecteur](images/architecture/14-routage-individuel-cible.svg)

## Implémentation v0.5.16

`AudioRoutingService` conserve un catalogue Qt `MediaDevices` unique. Il reçoit le modèle de widgets et sa révision depuis le shell, extrait les lecteurs intégrés (Twitch Favoris et vidéo locale) et dérive les demandes persistantes du modèle par `wid`. `WidgetHost` transmet explicitement `widgetId` et `audioRouting` aux pages ; chaque MediaPlayer existant garde son propre `RoutedAudioOutput`. Une demande modifiée ne touche pas les autres demandes. Une révision de page ou un changement de source ne change pas la clé ; supprimer un widget retire sa demande. Les commandes MPRIS, statistiques Twitch et aperçus Studio ne sont pas des lecteurs intégrés. Twitch Favoris reste unique dans le catalogue actuel ; plusieurs vidéos locales sont autorisées.

`AudioService`, `core/Audio.js` et les pistes natives du mixeur restent inchangés. En v0.5.17, le mixeur ajoute un accès séparé aux commandes des lecteurs. Le routage ne pilote ni les liens PipeWire ni les modules PulseAudio. Le store ajoute le champ `audioDeviceId` par widget. Les anciennes commandes IPC et le sélecteur Studio partagent la mutation `setAudioRoute`. Pas de nouvel onglet ni de lecteur anticipé.

![Routage indépendant par wid](images/architecture/15-routage-par-wid.svg)

## Utilisation dans Studio

Dans Pages et widgets, sélectionner Twitch Favoris ou une vidéo locale, puis ouvrir **Sortie audio** dans l’inspecteur. Sélectionner la sortie existante (par exemple 🎬 Media plutôt que 🎧 Media). « Défaut système » efface la demande ; un choix explicite de la sortie actuellement par défaut reste une affectation fixe. Les libellés identiques sont distingués par leur ID. La cible perdue reste dans la liste comme indisponible. Le changement s’applique sans créer de lecteur ni bus et est enregistré dans le JSON existant. En cas d’échec de validation ou store suspendu, la modification est refusée. Vérifier les erreurs de sauvegarde du store.

![Persistance de l’affectation](images/architecture/18-persistence-studio.svg)

![Maquette conceptuelle de l’inspecteur](images/architecture/21-maquette-inspecteur.svg)

Cette image est une reproduction statique approximative de la maquette, et non une capture de l’interface réelle.

![Maquette du sélecteur Studio présenté en v0.5.16](images/architecture/22-maquette-selecteur-studio.svg)

Depuis v0.5.17.4, le menu déroulant audio suit le zoom Studio hors du canvas : options de 44 px logiques, police du champ, largeur du champ si espace disponible, coche active. Les identifiants, affectations et refus restent inchangés.

![Comparaison du sélecteur audio avant/après, maquette](images/architecture/27-selecteur-audio-comparaison.svg)

## Configuration audio dans Studio et commandes natives

![Séparation de Studio, des lecteurs et du mixeur](images/architecture/24-separation-studio-lecteur-mixeur.svg)

Depuis v0.5.17.2, le bouton Lecteurs et son dialogue sont supprimés. Les commandes logiques du registre v0.5.17 restent disponibles en interne, via le vrai AudioOutput, sans piste synthétique. Le volume/mute utilisateur s’effectue dans les lecteurs ou sur les pistes PipeWire selon le niveau voulu. Studio reste l’espace de configuration des destinations persistantes ; son sélecteur est habillé selon StudioPalette. L’ancien [diagramme du popup](images/architecture/23-commandes-lecteurs-mixeur.svg) est historique. Le mute de protection et les routes par wid ne changent pas. Les noms des nœuds natifs ne sont pas déduits.

![Maquette statique approximative de l’inspecteur](images/architecture/25-maquette-inspecteur-audio.svg)

## Commandes IPC (persistantes depuis v0.5.16)

Depuis le dossier de la version active, dans un autre terminal pendant que le dashboard fonctionne :

```bash
quickshell -p "$PWD/shell.qml" ipc call edgedeck audioOutputs
quickshell -p "$PWD/shell.qml" ipc call edgedeck audioRoute twitch "ID_QT_MEDIA"
quickshell -p "$PWD/shell.qml" ipc call edgedeck audioRoute "widget:WID_VIDEO_1" "ID_QT_MUSIC"
quickshell -p "$PWD/shell.qml" ipc call edgedeck audioOutputs
quickshell -p "$PWD/shell.qml" ipc call edgedeck audioReset "widget:WID_VIDEO_1"
quickshell -p "$PWD/shell.qml" ipc call edgedeck audioReset twitch
```

`outputs` contient les sorties Qt existantes ; copier le champ `id` exact, préfixe `hex:` ou `text:` compris. `players` contient `wid`, `target` (argument IPC exact `widget:<wid>`), `role`, `pageId`, `label` et état de route. Exemple de destination : libellé « 🎬 Media », pas « 🎧 Media ». Aucun ID numérique PipeWire ou libellé n'est utilisé pour identifier la sortie. Les champs historiques `twitch` et `video` restent disponibles si le rôle désigne un seul lecteur ; une commande par rôle avec plusieurs instances est refusée (`ambiguous-role`), sans toucher leurs routes. `unknown-widget`, `unknown-role`, `no-instance` et `unknown-output` sont également explicites. Une réponse `ok:true` signifie une requête acceptée, pas la preuve du son reçu. La demande vide (`audioReset`) choisit le défaut. La relance restaure les demandes enregistrées. `store-unavailable` signale une configuration non prête ou une mutation refusée ; `ok:true` ne prouve pas une écriture physique réussie. Le champ est facultatif pour les anciens layouts.

### Perte d'une destination

Une route explicitement choisie qui disparaît conserve `requestedId` et passe à `unavailable-muted`, `blocked:true`. `RoutedAudioOutput` combine le mute volontaire (`userMuted`) et ce blocage : la cible Qt de secours peut apparaître dans `selectedId` mais le lecteur demande le silence. Le même ID reconnecté rétablit la route sans annuler le mute volontaire. Le défaut historique sans demande explicite reste le défaut système. Cette protection est applicative et réactive, pas une garantie d'absence de fuite transitoire au niveau du backend audio ; ne pas débrancher une destination pendant une diffusion confidentielle avant qualification matérielle. Un changement d'ID Qt doit être traité comme une cible indisponible, jamais résolu par libellé ambigu.

![Comportement lors de la perte de cible](images/architecture/16-mute-protection.svg)

## Recette avec les bus existants

Retour utilisateur v0.5.15 : `quickshell:output_FL → medias:playback_FL`, `quickshell:output_FR → medias:playback_FR` observés après sélection. Le nom reste générique ; 14 destinations étaient visibles. La recette v0.5.16 a été cochée 11/11 par l’utilisateur (sans nouveau journal complet). La v0.5.17 a échoué au démarrage (import QtQml manquant) ; l’utilisateur a ensuite montré le popup ouvert ; la recette complète et deux lecteurs simultanés restent à qualifier. En v0.5.17.2, le popup est retiré à sa demande. Les entrées de mesure ne sont pas des sorties de lecture.

![Graphe natif rapporté](images/architecture/17-routage-natif-confirme.svg)

![Sélection Qt vers medias, objectif du correctif v0.5.14.1](images/architecture/10-correctif-identifiants.svg)

L’historique des diagnostics AUX, déplacement refusé et recâblage manuel figure dans la [galerie](images/architecture/README.md#historique-et-propositions-remplacées-ou-abandonnées).

Dans `audioOutputs`, sélectionner l'ID de « 🎬 Media » pour Twitch et un autre ID existant pour la vidéo, par exemple Music. Contrôler dans QPWGraph ou `pw-link -l` que les sorties du lecteur rejoignent `medias:playback_FL/FR` (adapter aux ports réellement négociés), et que les autres flux restent sur leurs bus. Les liaisons medias → medias_headphones → Audient iD4 restent externes à EdgeDeck. L'ancien déplacement `pactl` a échoué avec `node.dont-reconnect=true` ; le recâblage QPWGraph manuel a fonctionné au niveau du graphe mais ne démontre pas le routage Qt natif. Tester sans patchbay imposant les routes, hors diffusion, sans modifier ses règles ni créer de bus.

## Limite Qt et étape suivante

L'API publique QML Qt 6.12 `AudioOutput` expose `device`, `muted` et `volume`, mais pas le nom de nœud PipeWire ni une carte de canaux imposée. L'identité logique `wid` ne renomme pas le flux natif : QPWGraph peut encore afficher `quickshell [quickshell]` et des AUX selon la négociation du périphérique. La négociation FL/FR est observée pour Twitch vers medias sur le poste utilisateur ; les autres destinations et lecteurs restent à tester ; ne pas promettre exactement deux ports FL/FR ou un nom `EdgeDeck-Twitch`. Étudier séparément la faisabilité d'un contrôle explicite du nom/format sans nouveau sink, moteur ni dépendance imposée. L’interface Studio et la persistance par instance sont livrées en v0.5.16, recette utilisateur cochée. La v0.5.17 permet l’identification logique et les commandes individuelles dans le mixeur sans identifier les nœuds natifs. Le nommage natif reste un chantier distinct. Musique et YouTube restent futurs.

Voir [contrat audio](contracts/audio-service.md), [QA](QA.md) et [roadmap](ROADMAP.md).

Références Qt : https://doc.qt.io/qt-6.12/qml-qtmultimedia-audiooutput.html ; https://doc.qt.io/qt-6.12/qaudiooutput.html ; https://doc.qt.io/qt-6/qml-qtmultimedia-mediadevices.html. La documentation ne constitue pas un test de la négociation PipeWire réelle.

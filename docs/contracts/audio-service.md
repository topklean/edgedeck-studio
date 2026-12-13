# Contrat audio — actuel et proposition de conception

## Complément candidat — Waveform audio

`AudioPeakBroker` est attaché à l’unique AudioService ; `AudioPeakTap` enregistre les demandes des mixeurs (page et tiroir) et des visualiseurs. Un seul grant par objet nœud ; révoquer avant d’accorder, désactiver à la sortie du viewport/page, en muet ou à la disparition, partager les crêtes du moniteur accordé. Les moniteurs existants restent dans leurs delegates ; pas de nouveau tracker ni modification du graphe ou du routage. Qt/PipeWire réel à qualifier. Les modes utilisent les crêtes natives validées, non les échantillons PCM et non des bandes de fréquence ; maximum par canal des flux applicatifs de lecture en automatique (MONO répliqué sur les deux canaux), entrée/sortie/application explicitement sélectionnable. Les profils graphiques stationnaires ont 64 ancrages internes, aucun défilement ni rotation ; rendu 32/64 points, mesure 40 ms, interpolation 20 ms, attaque/release, maintien des crêtes, arrêt au silence stabilisé et remise à zéro lors de perte/source invalide. Les états d’animation sont volatils, sans historique de signal. L’aperçu Studio ne s’enregistre pas et ne lance pas de timer audio.

## Mesures natives v0.5.17.6

Les sept sabots existants conservent leurs identifiants, leurs formes et leur course ; retrait des contours/ombres noirs et rail pro dérivé du thème. Nouveau choix opt-in `soft-b` (Épuré — B), rail 14–18 px et poignée compacte. Le vumètre utilise les mesures individuelles de `PwNodePeakMonitor.peaks` et la carte capturée `channels`, avec un seul moniteur par piste visible. FL/FR : deux colonnes de 14 segments, MONO : une colonne M, AUX/surround/inconnu ou mesure incohérente : indisponible. Aucune duplication ni nouveau flux de capture ; garde de compatibilité historique conservée. Schéma 1, routage, volumes, mute et gestes inchangés. Qt/PipeWire réel à qualifier. `peakValues` exige le même nombre de canaux et de mesures, des valeurs finies positives ou nulles, des positions compatibles ; une carte inversée est réordonnée par position. Aucun échantillon ni nouvelle configuration. API : [PwNodePeakMonitor 0.3.2](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Pipewire/PwNodePeakMonitor/).

## Existant (v0.5.17.1)

`modules/audio/AudioService.qml` est un Scope non visuel, instancié une seule fois par le shell, indépendant de la durée de vie des widgets. Il est seul propriétaire du `PwObjectTracker` sur le catalogue brut `trackedAudioNodes` (y compris les flux non prêts). `audioCandidates` filtre après tracking. À l’initialisation et lors de changements, `syncAudioNodes()` ne remplace `audioNodes` que si les références ou leur ordre changent. Le shell expose `audioNodes` par alias et délègue `audioKey(node)` : même tableau et mêmes références, pas de copie, pas de second tracker. Les consommateurs doivent lire ce catalogue, sans muter le tableau. Le catalogue PipeWire ne porte pas de routage ; le prototype Qt est séparé. Les nœuds disparaissants ne sont pas à conserver comme identifiants persistants.

Le shell expose `audioNodes` à ses consommateurs. `AudioLogic.key(node)` préfixe `out:`, `in:`, `app:` ou `capture:` et privilégie `node.name`, puis description, puis ID temporaire. `mixerNodes` exclut les flux techniques du moniteur ; `sameNodes` évite des changements inutiles. `AudioMixer` agit sur `node.audio`, pas sur un service de routage. `DrawerSettings` et le tiroir utilisent le même catalogue. Aucun champ de bus persistant ni API de création. Garde `peakChannelsSupported` MONO/FL-FR.

## Routage Qt livré — interface persistante

`AudioRoutingService.qml` possède un catalogue `MediaDevices` unique ; il reçoit `widgetModel` et `widgetRevision` du shell. `AudioRouting.js` extrait les instances intégrées de ce modèle, résout l’ID Qt exact (`hex:` pour ArrayBuffer, `text:` pour chaîne) et dérive les demandes persistantes depuis `widgets[].audioDeviceId` et la révision du store. Le service ne conserve pas de deuxième registre mutable. Studio et IPC appellent `setRoute`, qui vérifie la destination puis délègue à `DashboardStore.setAudioRoute`. La clé `widget:<wid>` évite les collisions avec les rôles et les propriétés JavaScript. Le `wid` globalement unique est transmis par WidgetHost, indépendant de la page, du libellé et de la source. Une suppression du widget retire sa route du modèle et du JSON. L’ancien layout sans champ garde le défaut. La contrainte actuelle d'un seul Twitch Favoris reste en vigueur. `RoutedAudioOutput.qml` lie l’objet Qt original à `device`, et combine `userMuted` et `routeBlocked` ; le volume est inchangé. Aucun lecteur en plus, aucun flux d'aperçu.

IPC `audioOutputs():string`, `audioRoute(target,deviceId):string`, `audioReset(target):string`. `target` vaut `widget:<wid>` ; les anciens rôles `twitch`/`video` sont acceptés uniquement s’ils désignent une seule instance. `players` contient l’identité et les états de toutes les instances intégrées. Les requêtes invalides ou ambiguës ne modifient aucune route. Une cible perdue reste demandée et déclenche `unavailable-muted` / `blocked:true` ; le retour du même ID restaure la route et préserve le mute volontaire. Protection réactive, non garantie matérielle en cas de changement brutal ; la cible Qt de secours éventuellement affichée n’est pas une autorisation de lecture. `selectedId` est la valeur résolue pour Qt, pas une preuve de liaison dans PipeWire. Le défaut reste le comportement sans affectation. Voir [commandes et limites](../AUDIO_ROUTING.md).

![Contrat de persistance et routage](../images/architecture/18-persistence-studio.svg)

`audioReset` persiste le défaut ; `store-unavailable` signale un refus de mutation. `ok:true` signifie mutation acceptée, pas confirmation indépendante d’écriture physique ni de son reçu ; le statut store signale les erreurs de sauvegarde. Un ID absent bien formé reste affiché dans l’inspecteur. Voir [configuration](../CONFIGURATION.md).

## Commandes logiques des lecteurs (v0.5.17)

`AudioRoutingService.liveHandles` est transitoire, distinct du modèle des routes. `RoutedAudioOutput` enregistre le couple wid/objet Qt vivant, avec un writer de volume facultatif, et le retire à la destruction ou changement de service/wid. `controlFor` n’accepte qu’une instance connue et un handle unique. `setPlayerVolume` valide [0,1] et `setPlayerMuted` exige un booléen ; le writer Twitch conserve l’INI historique. La commande de mute modifie uniquement `userMuted`. Les commandes Qt n’altèrent ni `audioDeviceId`, ni les objets `PwNode`, ni les moniteurs. Le bouton Lecteurs est retiré en v0.5.17.2 ; le contrat interne reste inchangé et ne crée aucun faux nœud. Le nom natif n’est pas garanti ni deviné.

![Séparation des responsabilités](../images/architecture/24-separation-studio-lecteur-mixeur.svg)

## Suite proposée

- Pas de gestionnaire de création/suppression de bus : demande utilisateur explicite. Le sélecteur et la persistance sont livrés ; recette réelle encore requise. Aucun changement de défaut système, de graphe externe, de profil audio ni de règles QPWGraph/WirePlumber.
- Identité de flux native et format stéréo : l'API QML AudioOutput documentée n'expose ni nom de nœud ni choix de carte de canaux. Ne pas confondre l'identité logique avec le nom visible dans QPWGraph. Étude complémentaire avant toute dépendance ou autre moteur.
- Mixeur : commandes logiques par wid livrées ; le nommage natif des flux reste non résolu. Préserver le catalogue unique, les clés historiques, les gestes, l'ordre et le garde-fou AUX. Pas de routage MPRIS externe, ni d'automatisation OBS.

Tests : résolution pure, indépendance de deux instances du même rôle, requêtes ambiguës, suppression, reconnexion simulée, QML sans source (trois lecteurs), recette réelle de deux destinations existantes et continuité de lecture. Voir [QA](../QA.md). Ne jamais assimiler une simulation ou une sélection IPC à la preuve du graphe physique.

Correctif v0.5.17.1 : `RoutedAudioOutput` importe explicitement QtQml pour ses signaux attachés Component de cycle de vie. Aucune modification du contrat de registre ou de route.

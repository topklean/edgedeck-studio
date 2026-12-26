# Routage audio individuel — EdgeDeck Studio

> Version compacte. Documentation complète archivée : [backup intégral](history/v0.6.10-full-2026-12-26/docs/AUDIO_ROUTING.md).

## Principe
Les widgets lecteurs intégrés (`favorites`, `video`, `music_player`) disposent d’un champ schéma 1 facultatif `audioDeviceId` (`core/LayoutOptions.js`) permettant de router leur sortie audio vers un périphérique Qt/PipeWire distinct sans impacter la sortie par défaut du système.

## Composants clés
- **Catalogue sorties** : `modules/audio/AudioRoutingService.qml` (unique `MediaDevices` dans `shell.qml`) + logique pure `modules/audio/AudioRouting.js`.
- **Format `audioDeviceId`** : `""` (sortie système par défaut), `hex:<octets>` ou `text:<id>` (opaque Qt, max 4096 car., validé par `Layout.audioDeviceId`). Une valeur sauvegardée bien formée mais temporairement absente reste intacte.
- **Consommateurs** : `RoutedAudioOutput.qml` (`pages/FavoritesPage.qml`, `widgets/VideoWidget.qml`) et `widgets/MusicPlayerEngine.qml` (réouverture propre au changement de route).
- **Studio & IPC** : `studio/StudioAudioRoute.qml` (`DashboardStore.setAudioRoute(wid, id)`), commandes IPC `audioOutputs()`, `audioRoute(target, deviceId)`, `audioReset(target)`.
- **Note PipeWire / qpwgraph** : un lien patchbay persistant externe (ex. `quickshell → medias`) peut dupliquer un flux vers deux sorties ; vérifier avec `pw-link -l | grep -i quickshell`.

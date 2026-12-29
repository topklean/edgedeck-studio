# Module media

## Responsabilité
Lecteurs locaux, MPRIS et sorties audio.

## Points d’entrée
`modules/audio/RoutedAudioOutput.qml`, `core/MediaService.qml`, `core/MusicService.qml`, `modules/music/MODULE_CONTEXT.md`, `modules/audio/AudioRoutingService.qml`, `pages/VideoPage.qml`, `widgets/MusicPlayerWidget.qml`, `widgets/MusicPlayerEngine.qml`, `widgets/MusicPlayer.js`, `studio/StudioMusicPlayerProperties.qml`, `backend/music_worker.py`, `backend/music_library.py`, `backend/music_metadata.py`. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Vidéo locale en pause hors page ; lecteur de musique local (`music_player`) porté par un service partagé unique par profil (`core/MusicService.qml`, 1 seul moteur `QtMultimedia` isolé dans `MusicPlayerEngine.qml`, aperçu Studio passif) synchronisant toutes les instances (même lecture, même playlist/album, même file « À suivre »), bibliothèque partagée par profil (`music-library.json` conservée même si le widget est supprimé), reprise complète à l’ouverture (`music-state.json` : playlist/album/piste/position/vue/tri/file), vues intelligentes (`smart:recent|most_played|lossless`), Favoris 1-tap (`Favoris.m3u8`), menu contextuel piste, vue Albums/Dossiers par jaquettes et waveform scrubbable + live ; MPRIS externe ; routes par `wid`, mute de protection distinct.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/media/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh media` ; suite complète avant livraison. Recette réelle si impact runtime.

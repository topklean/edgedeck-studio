# Module media

## Responsabilité
Lecteurs locaux, MPRIS et sorties audio.

## Points d’entrée
`modules/audio/RoutedAudioOutput.qml`, `core/MediaService.qml`, `modules/audio/AudioRoutingService.qml`, `pages/VideoPage.qml`, `widgets/MusicPlayerWidget.qml`, `widgets/MusicPlayerEngine.qml`, `widgets/MusicPlayer.js`, `studio/StudioMusicPlayerProperties.qml`, `backend/music_library.py`, `backend/music_metadata.py`. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Vidéo locale en pause hors page ; lecteur de musique local (`music_player`) multi-formats lossy/lossless avec continuité hors page configurable, tags étendus + cache disque + pochettes embarquées, playlists standard (M3U/M3U8/PLS/XSPF), Favoris 1-tap (`Favoris.m3u8`), ajout anti-doublon/lots, renommage/duplication/export dans le tiroir, tri réversible M04 (`sortMode`), file d’attente « À suivre » + indicateur, reprise de session par profil (`resumeSession`), vues intelligentes (`smart:recent|most_played|lossless`), menu contextuel piste (`⋯`/clic droit/appui long), vue Albums/Dossiers par jaquettes (`viewMode`), et waveform scrubbable + live (moteur `QtMultimedia` isolé dans `MusicPlayerEngine.qml`, aperçu Studio passif) ; MPRIS externe ; routes par `wid`, mute de protection distinct.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/media/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh media` ; suite complète avant livraison. Recette réelle si impact runtime.

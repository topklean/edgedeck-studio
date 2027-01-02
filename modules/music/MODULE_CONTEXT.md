# Module `music`

## Responsabilité
Architecture modulaire isolée du lecteur de musique local (`music_player`) : client RPC persistant vers le worker Python, primitives UI réutilisables, barre de transport, vue waveform, vues pistes/albums/dossiers/détail, rail A–Z, overlays chargés à la demande (`Loader`) et tiroir des playlists.

## Points d’entrée
- **Transport RPC & jobs longs** : `modules/music/MusicBackendClient.qml` ↔ `backend/music_worker.py` (worker JSON-lines persistant, corrélation `id`, filtrage `callLatest(tag)`) ; `modules/music/MusicJobsController.qml` (jobs longs streamés `--progress` `scan-index` & `enrich-batch` avec annulation live).
- **Primitives UI** : `modules/music/MusicIconGlyph.qml`, `modules/music/MusicPlayerBtn.qml`, `modules/music/MusicMediaCtrlBtn.qml`.
- **Vues & contrôles** : `modules/music/MusicBackdrop.qml`, `modules/music/MusicNowPlayingView.qml`, `modules/music/MusicLyricsView.qml`, `modules/music/LyricsParser.js`, `modules/music/MusicPlaylistsSidebar.qml`, `modules/music/MusicPlaylistListContent.qml`, `modules/music/MusicTransportBar.qml`, `modules/music/MusicWaveformView.qml`, `modules/music/MusicTrackListView.qml`, `modules/music/MusicGroupsGridView.qml`, `modules/music/MusicGroupsListView.qml`, `modules/music/MusicGroupDetailView.qml`, `modules/music/MusicAzRail.qml`.
- **Overlays paresseux (`Loader`)** : `modules/music/MusicTrackContextMenu.qml`, `modules/music/MusicQueuePanel.qml`, `modules/music/MusicTargetPlaylistPicker.qml`, `modules/music/MusicGenrePicker.qml`, `modules/music/MusicBackdropQuickMenu.qml`, `modules/music/MusicPlaylistDrawer.qml`, `modules/music/MusicCoverPicker.qml`.
- **Inspecteur Studio extrait** : `modules/music/StudioMusicEnrichSection.qml`.
- **Backend Python découpé** : `backend/music_worker.py`, `backend/music_library.py`, `backend/music_config.py`, `backend/music_session.py`, `backend/music_playlist_formats.py`, `backend/music_waveform.py`, `backend/music_pickers.py`, `backend/music_thumbs.py`, `backend/music_index.py`, `backend/music_metadata.py`, `backend/music_enrich.py`.
- **Façades publiques conservées** : `core/MusicService.qml` (service unique par profil), `widgets/MusicPlayerWidget.qml` (widget Deck/Studio), `widgets/MusicPlayerEngine.qml`, `widgets/MusicPlayer.js`, `studio/StudioMusicPlayerProperties.qml`.

## Invariants
- 1 seul worker Python persistant (`music_worker.py`) pour toutes les requêtes rapides, mutations, waveforms, session et configuration Studio ; seuls les jobs longs streamés (`scan-index`, `enrich-batch`) et les sélecteurs de fichiers natifs (`pick-*`) utilisent un `Process` dédié afin de ne jamais bloquer le worker.
- Overlays contextuels, file « À suivre », sélecteur de playlist cible et contenu du tiroir des playlists chargés à la demande via `Loader`.
- 100 % rétrocompatible avec le schéma 1, les profils existants (`music-library.json`, `music-state.json`) et `StreamDeckRuntime.qml`.

## Validation
- `python3 -m unittest tests/test_music_worker.py tests/test_music_library.py tests/test_music_index.py tests/test_music_metadata.py tests/test_music_enrich.py`
- `node tests/test_music_player.js`
- `python3 scripts/test-qml.py lint`

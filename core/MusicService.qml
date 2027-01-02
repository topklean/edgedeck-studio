import QtQuick
import Quickshell
import "../widgets/MusicPlayer.js" as MusicLogic
import "../modules/music/LyricsParser.js" as LyricsParser
import "../modules/music" as MusicMod

// Single shared music player service per EdgeDeck profile.
// Guarantees one audio engine, one PipeWire stream, synchronized playback & playlists
// across all MusicPlayerWidget instances, and full session resume on startup.
Item {
    id: svc
    visible: false

    property var coreDaemon: null
    property var audioRouting: null
    property var fileBrowser: null
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    enabled: false
    property string activeWidgetId: ""
    property string fallbackFolderPath: ""
    property string defaultMusicDir: ""
    property bool resumeSession: true
    property bool continueOffPage: true
    property bool volumeNormEnabled: false
    property string volumeNormMode: "track"
    property int volumeNormTargetLufs: -14
    property real currentNormGainDb: 0
    property real currentNormFactor: 1.0
    property string currentNormSource: "none"
    property var _loudnessCache: ({})
    property string _loudnessForPath: ""
    property string _prefetchedLoudnessPath: ""
    onVolumeNormEnabledChanged: _refreshCurrentLoudness()
    onVolumeNormModeChanged: _refreshCurrentLoudness()
    onVolumeNormTargetLufsChanged: _refreshCurrentLoudness()
    onCurrentTrackChanged: {
        _refreshCurrentLoudness()
        _onCurrentTrackLyricsSync()
    }
    property bool defaultShuffle: false
    property string defaultRepeatMode: "all"
    property bool anyWidgetActivePage: false
    property string externalActivePlaylist: ""
    property int libraryRevision: 0

    signal libraryChanged()
    signal waveformFrameTick()
    signal trackFocusRequested()
    signal enrichFinished()
    signal tracksModelReset()
    signal groupsModelReset()
    signal jumpTracksToIndex(int targetIndex)
    signal jumpGroupsToIndex(int targetIndex)

    readonly property string backendScript: Quickshell.shellDir + "/backend/music_library.py"
    readonly property string effectiveFolder: fallbackFolderPath.length > 0 ? fallbackFolderPath : defaultMusicDir

    // Shared library & navigation state
    property var playlists: []
    property string currentPlaylistId: ""
    property string currentPlaylistName: ""
    property bool currentPlaylistEditable: false
    property bool currentPlaylistIsSmart: false
    property real currentPlaylistDuration: 0
    readonly property int tracksPageSize: 300
    readonly property int groupsPageSize: 160
    property var tracks: []
    property var _tracksPages: ({})
    property int tracksPagesRev: 0
    property int loadedTracksCount: 0
    property int totalTracksCount: 0
    property int tracksBaseOffset: 0
    property string tracksActiveLetter: ""
    property bool hasMoreTracks: false
    property bool loadingTracksView: false
    property bool loadingMoreTracks: false
    property int _wantedTrackPage: -1
    property int _pendingAutoPlayIndex: -1
    property var indexedGroups: []
    property var _groupsPages: ({})
    property int groupsPagesRev: 0
    property int loadedGroupsCount: 0
    property int totalGroupsCount: 0
    property int groupsBaseOffset: 0
    property string groupsActiveLetter: ""
    property bool hasMoreGroups: false
    property bool loadingGroupsView: false
    property bool loadingMoreGroups: false
    property bool loadingGroupDetail: false
    property int _wantedGroupPage: -1
    property var indexedGroupTracks: []
    property var selectedGroupMeta: null
    property var activeTrackObj: null
    property var _groupsViewCache: ({})
    property var _scrollPositions: ({})
    property bool indexing: false
    property string indexPhase: ""
    property int indexDiscovered: 0
    property int indexProcessed: 0
    property int indexTotal: 0
    property int indexPercent: -1
    property string indexCurrentFolder: ""
    property bool enriching: false
    property int enrichProcessed: 0
    property int enrichTotal: 0
    property int enrichPercent: -1
    property int enrichCoversAdded: 0
    property string enrichCurrentItem: ""
    property bool enrichingSingleTrack: false
    property bool coverCandidatesLoading: false
    property bool coverApplying: false
    property string coverPickerTrackPath: ""
    property string coverPickerFolderPath: ""
    property string coverPickerAlbum: ""
    property string coverPickerArtist: ""
    property string coverPickerCurrentPath: ""
    property var coverLocalCandidates: []
    property var coverOnlineCandidates: []
    property string activeSearchQuery: ""
    property bool hdOnlyFilter: false
    property string genreFilter: ""
    property var availableGenres: []
    readonly property string indexShortBadge: {
        if (indexing) {
            if (indexPhase === "discovering") return indexDiscovered > 0 ? (indexDiscovered + "…") : "…"
            if (indexPercent >= 0) return indexPercent + " %"
            return "…"
        }
        if (enriching) {
            if (enrichPercent >= 0) return "✦ " + enrichPercent + " %"
            return "✦ …"
        }
        return ""
    }
    readonly property string indexStatusText: {
        if (indexing) {
            if (indexPhase === "discovering")
                return indexDiscovered > 0
                    ? tr("musicService.discoveringCount", { count: indexDiscovered }, "Découverte · " + indexDiscovered + " fichiers…")
                    : tr("musicService.discoveringFolders", null, "Découverte des dossiers…")
            if (indexTotal > 0)
                return tr("musicService.indexingProgress", { processed: indexProcessed, total: indexTotal, pct: Math.max(0, indexPercent) }, "Indexation · " + indexProcessed + " / " + indexTotal + " (" + Math.max(0, indexPercent) + " %)")
            return tr("musicService.indexingRunning", null, "Indexation en cours…")
        }
        if (enriching) {
            if (enrichTotal > 0)
                return tr("musicService.enrichingProgress", { processed: enrichProcessed, total: enrichTotal, pct: Math.max(0, enrichPercent) }, "Enrichissement · " + enrichProcessed + " / " + enrichTotal + " (" + Math.max(0, enrichPercent) + " %)")
            return tr("musicService.enrichingRunning", null, "Enrichissement en ligne…")
        }
        return ""
    }
    readonly property int backgroundPercent: indexing ? indexPercent : (enriching ? enrichPercent : -1)
    property var libraryTracks: []
    property var favoritesMap: ({})
    property string viewMode: "tracks"
    property string selectedGroupKey: ""
    property string sortMode: "custom"
    readonly property bool isIndexedPlaylist: currentPlaylistId === "__folder__" || currentPlaylistId === "smart:lossless"

    // Shared playback & queue state
    property var playQueue: []
    property var activeQueuedTrack: null
    property int currentIndex: -1
    property bool shuffle: false
    property string repeatMode: "all"
    property var shuffleOrder: []
    property var _randomBuffer: []
    property var _randomHistory: []
    property bool _pendingRandomPlay: false
    property var _groupContextTracks: []
    property int _groupContextIndex: -1
    property var _groupShuffleOrder: []
    property real volumeLevel: 0.75
    property bool muted: false
    property string statusMessage: ""
    property string feedbackMessage: ""
    property bool libraryLoaded: false
    property int consecutiveErrors: 0

    // Shared waveform state
    property var waveformBars: MusicLogic.demoWaveform(96)
    property string waveformForPath: ""
    property bool waveformLoading: false
    property real livePhase: 0
    property string _queuedWavePath: ""

    // Session resume internal state
    property bool _sessionRestored: false
    property bool _pendingResumeGroupRestore: false
    property string _pendingResumeTrackPath: ""
    property var _pendingResumeTrackObj: null
    property real _pendingResumePositionMs: 0
    property real _restoredPreviewPosMs: 0
    property int _ignoreNextLibraryRevision: 0
    property string lastTargetPlaylistId: ""
    property real dockPosX: -1
    property real dockPosY: -1

    // Lyrics & Karaoke state (Lots 1 + 2 + 3)
    property string lyricsMode: "off"          // "off" | "panel" | "karaoke"
    property bool lyricsOnlineEnabled: false   // opt-in LRCLIB lookup
    property bool lyricsSaveSidecarLrc: false  // opt-in atomic <track>.lrc sidecar write alongside audio file
    property string karaokeAudioEngine: "dsp"  // "dsp" (ffmpeg) | "demucs" (AI)
    property bool lyricsLoading: false
    property bool lyricsAlbumFetching: false
    property string lyricsTrackPath: ""
    property string lyricsSource: ""
    property string lyricsSyncedRaw: ""
    property string lyricsPlainRaw: ""
    property var lyricsParsed: ({ hasLyrics: false, synced: false, hasWordTiming: false, fileOffsetMs: 0, lines: [], plainLines: [] })
    property int lyricsOffsetMs: 0
    property bool vocalCutEnabled: false
    property bool vocalCutPreparing: false
    property string vocalCutTrackPath: ""
    property string vocalCutAudioUrl: ""
    property string vocalCutActiveEngine: ""
    property bool vocalCutFfmpegAvailable: false
    property bool vocalCutDemucsAvailable: false
    property int vocalCutCachedFiles: 0

    readonly property var managedPlaylists: {
        if (!Array.isArray(playlists)) return []
        return playlists.filter(p => p && p.kind === "managed")
    }
    readonly property var currentTrack: {
        if (activeQueuedTrack && activeQueuedTrack.path) return activeQueuedTrack
        if (activeTrackObj && activeTrackObj.path) return activeTrackObj
        if (currentIndex >= 0) {
            const tr = trackAt(currentIndex)
            if (tr && tr.path) return tr
        }
        return null
    }
    readonly property var engine: engineLoader.item
    readonly property bool isPlaying: !!engine && engine.playing
    readonly property real durationMs: {
        if (engine && engine.duration > 0) return engine.duration
        if (currentTrack && currentTrack.duration > 0) return currentTrack.duration * 1000
        return 0
    }
    readonly property real positionMs: {
        if (engine && engine.position > 0) return engine.position
        return _restoredPreviewPosMs > 0 ? _restoredPreviewPosMs : 0
    }
    readonly property real progressRatio: durationMs > 0 ? Math.max(0, Math.min(1, positionMs / durationMs)) : 0
    readonly property string displayTitle: {
        if (engine && engine.metaTitle) return engine.metaTitle
        if (currentTrack && currentTrack.title) return currentTrack.title
        return tracks.length > 0 ? tr("musicService.selectTrack", null, "Sélectionne une piste") : tr("music.noTrackLoaded", null, "Aucune piste chargée")
    }
    readonly property string displayArtist: {
        const a = (engine && engine.metaArtist) || (currentTrack ? currentTrack.artist : "")
        const al = (engine && engine.metaAlbum) || (currentTrack ? currentTrack.album : "")
        if (a && al) return a + " · " + al
        if (a) return a
        if (al) return al
        return currentPlaylistName || effectiveFolder || tr("music.musicFolderFallback", null, "Dossier musical")
    }
    readonly property string formatTag: MusicLogic.formatTrackBadge(currentTrack)
    readonly property string currentCoverUrl: (currentTrack && currentTrack.coverUrl) ? currentTrack.coverUrl : ""
    readonly property string currentFullCoverUrl: (currentTrack && (currentTrack.coverFullUrl || currentTrack.coverUrl)) ? (currentTrack.coverFullUrl || currentTrack.coverUrl) : ""
    readonly property string currentBackCoverUrl: (currentTrack && currentTrack.backCoverUrl) ? currentTrack.backCoverUrl : ""
    readonly property real liveLevel: MusicLogic.liveEnvelopeAt(waveformBars, progressRatio, muted ? 0 : volumeLevel, isPlaying, livePhase)
    readonly property var upNextInfo: {
        void(tracksPagesRev)
        if (repeatMode === "one" && currentTrack)
            return { track: currentTrack, index: currentIndex, source: "repeat-one", queueCount: Array.isArray(playQueue) ? playQueue.length : 0 }
        if (Array.isArray(playQueue) && playQueue.length > 0 && playQueue[0])
            return { track: playQueue[0], index: -1, source: "queue", queueCount: playQueue.length }
        if (Array.isArray(_groupContextTracks) && _groupContextTracks.length > 0) {
            const gNext = MusicLogic.nextTrackIndex(_groupContextIndex, _groupContextTracks.length, repeatMode, shuffle, _groupShuffleOrder, false)
            if (gNext >= 0 && gNext < _groupContextTracks.length)
                return { track: _groupContextTracks[gNext], index: gNext, source: "playlist", queueCount: 0 }
            return null
        }
        if (isIndexedPlaylist && shuffle) {
            if (Array.isArray(_randomBuffer) && _randomBuffer.length > 0 && _randomBuffer[0])
                return { track: _randomBuffer[0], index: -1, source: "playlist", queueCount: 0 }
            return null
        }
        if (isIndexedPlaylist && !shuffle) {
            const nIdx = MusicLogic.nextTrackIndex(currentIndex, totalTracksCount, repeatMode, false, [], false)
            const nTr = nIdx >= 0 ? trackAt(nIdx) : null
            return nTr ? { track: nTr, index: nIdx, source: "playlist", queueCount: 0 } : null
        }
        return MusicLogic.peekNextTrack(tracks, currentIndex, repeatMode, shuffle, shuffleOrder, playQueue)
    }
    readonly property string upNextText: {
        void activeLocale
        return MusicLogic.formatUpNext(upNextInfo, i18n)
    }
    readonly property bool currentTrackIsFavorite: MusicLogic.isFavoriteTrack(favoritesMap, currentTrack)

    onEnabledChanged: {
        if (enabled && !libraryLoaded) refreshLibrary()
        if (!enabled && engine && engine.playing) engine.pause()
    }
    onAnyWidgetActivePageChanged: {
        if (!anyWidgetActivePage && !continueOffPage && engine && engine.playing)
            engine.pause()
    }
    onDefaultShuffleChanged: {
        if (!_sessionRestored) return
        if (shuffle !== defaultShuffle) {
            shuffle = defaultShuffle
            _onShuffleToggled()
        }
    }
    onDefaultRepeatModeChanged: {
        if (!_sessionRestored || !defaultRepeatMode) return
        if (repeatMode !== defaultRepeatMode) repeatMode = defaultRepeatMode
    }
    property string _lastExternalPlaylist: ""
    onExternalActivePlaylistChanged: {
        if (!enabled || !_sessionRestored || !libraryLoaded) {
            _lastExternalPlaylist = externalActivePlaylist
            return
        }
        if (externalActivePlaylist && externalActivePlaylist !== _lastExternalPlaylist && externalActivePlaylist !== currentPlaylistId) {
            _lastExternalPlaylist = externalActivePlaylist
            selectPlaylist(externalActivePlaylist)
        }
    }
    onLibraryRevisionChanged: {
        if (!enabled || !libraryLoaded) return
        if (_ignoreNextLibraryRevision > 0) {
            _ignoreNextLibraryRevision--
            return
        }
        refreshLibrary()
    }

    function notifySharedLibraryChanged() {
        _ignoreNextLibraryRevision++
        libraryChanged()
    }

    function showFeedback(msg) {
        if (!msg) return
        feedbackMessage = msg
        feedbackClearTimer.restart()
    }

    Timer {
        id: feedbackClearTimer
        interval: 2800
        repeat: false
        onTriggered: svc.feedbackMessage = ""
    }

    // Isolated single QtMultimedia playback engine (shared across all widget instances)
    Loader {
        id: engineLoader
        active: svc.enabled && !!svc.audioRouting
        onActiveChanged: syncEngine()
        Component.onCompleted: syncEngine()
        function syncEngine() {
            if (active) {
                if (status === Loader.Ready && item) return
                setSource(Qt.resolvedUrl("../widgets/MusicPlayerEngine.qml"), {
                    audioRouting: svc.audioRouting,
                    widgetId: svc.activeWidgetId,
                    volume: svc.volumeLevel,
                    gainFactor: svc.currentNormFactor,
                    userMuted: svc.muted
                })
            } else {
                source = ""
            }
        }
        onLoaded: {
            item.audioRouting = Qt.binding(() => svc.audioRouting)
            item.widgetId = Qt.binding(() => svc.activeWidgetId)
            item.volume = svc.volumeLevel
            item.gainFactor = Qt.binding(() => svc.currentNormFactor)
            item.userMuted = svc.muted
            if (svc.currentTrack && svc.currentTrack.url && !item.sourceUrl) {
                item.loadAtPosition(svc.currentTrack.url, svc._restoredPreviewPosMs, false)
            }
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("[EdgeDeck music] failed to load MusicPlayerEngine.qml")
                svc.statusMessage = svc.tr("musicService.qtMultimediaUnavailable", null, "Moteur QtMultimedia indisponible.")
            }
        }
    }

    Connections {
        target: svc.engine
        function onTrackEnded() {
            svc.consecutiveErrors = 0
            svc.playNext(true)
        }
        function onErrorOccurred(msg) {
            svc.statusMessage = msg
            svc.consecutiveErrors++
            if (svc.tracks.length > 1 && svc.consecutiveErrors < Math.min(5, svc.tracks.length)) {
                svc.statusMessage = svc.tr("musicService.unreadableSkipping", null, "Piste illisible, passage à la suivante…")
                skipBrokenTimer.restart()
            }
        }
        function onPositionChanged() { svc.waveformFrameTick() }
        function onPlayingChanged() {
            if (svc.isPlaying) {
                svc.consecutiveErrors = 0
                svc.statusMessage = ""
                svc._restoredPreviewPosMs = 0
            } else {
                svc.scheduleSaveSession(true)
            }
            svc.waveformFrameTick()
        }
        function onVolumeChanged() {
            if (svc.engine && Math.abs(svc.engine.volume - svc.volumeLevel) > 0.005)
                svc.volumeLevel = svc.engine.volume
        }
    }

    Timer {
        id: skipBrokenTimer
        interval: 250
        repeat: false
        onTriggered: svc.playNext(false)
    }

    Timer {
        id: liveTimer
        interval: 60
        repeat: true
        running: svc.enabled && svc.isPlaying
        onTriggered: {
            svc.livePhase += 0.28
            svc.waveformFrameTick()
        }
    }

    // Persistent JSON-lines RPC worker for all fast queries, mutations, waveform & session I/O.
    // Streaming long jobs (scan-index / enrich-batch) keep dedicated Processes below.
    MusicMod.MusicBackendClient {
        id: backendClient
        coreDaemon: svc.coreDaemon
        autoStart: svc.enabled && !(svc.coreDaemon && Quickshell.env("EDGE_LEGACY_MUSIC") !== "1")
    }

    function callBackend(cmd, args, payload, callback) {
        return backendClient.call(cmd, args, payload, callback)
    }

    function callBackendLatest(tag, cmd, args, payload, callback) {
        return backendClient.callLatest(tag, cmd, args, payload, callback)
    }

    property bool _listBusy: false
    property bool _listPendingRefresh: false
    property bool _tracksBusy: false
    property bool _tracksAppendBusy: false
    property int _tracksRequestedPage: -1
    property bool _groupsBusy: false
    property bool _groupsAppendBusy: false
    property int _groupsRequestedPage: -1
    property bool _randomBusy: false
    property bool _waveBusy: false
    property var _waveformCache: ({})
    property string _prefetchedWavePath: ""
    property bool _folderBrowseBusy: false
    property bool _mutateBusy: false
    property bool _sessionSaveBusy: false
    property bool _sessionSaveDirty: false

    function _applyListResult(data) {
        if (data && data.ok && Array.isArray(data.playlists)) {
            svc.playlists = data.playlists
            if (Array.isArray(data.favoritesPaths))
                svc.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
            let sessionPlId = ""
            const hasSavedSession = !!(data.session && typeof data.session === "object" && (
                Number(data.session.updatedAt || 0) > 0
                || String(data.session.trackPath || "").trim().length > 0
                || String(data.session.selectedGroupKey || "").trim().length > 0
                || String(data.session.playlistId || "").trim().length > 0
            ))
            if (!svc._sessionRestored && svc.resumeSession && hasSavedSession) {
                svc._sessionRestored = true
                svc._lastExternalPlaylist = svc.externalActivePlaylist
                const st = MusicLogic.normalizeSessionState(data.session)
                if (st.playlistId) sessionPlId = st.playlistId
                if (st.trackPath) {
                    svc._pendingResumeTrackPath = st.trackPath
                    svc._pendingResumeTrackObj = (data.session.track && typeof data.session.track === "object") ? data.session.track : null
                    svc._pendingResumePositionMs = st.positionMs
                }
                svc.viewMode = st.viewMode || "tracks"
                svc.selectedGroupKey = st.selectedGroupKey || ""
                svc._pendingResumeGroupRestore = (svc.viewMode !== "tracks" && svc.selectedGroupKey.length > 0)
                svc.sortMode = st.sortMode || "custom"
                if (Array.isArray(st.queueTracks) && st.queueTracks.length > 0)
                    svc.playQueue = st.queueTracks
                svc.shuffle = st.shuffle
                svc.repeatMode = st.repeatMode
                svc.muted = st.muted
                svc.volumeLevel = Math.max(0, Math.min(1, st.volume / 100.0))
                svc.dockPosX = st.dockPosX
                svc.dockPosY = st.dockPosY
                if (svc.engine) {
                    svc.engine.volume = svc.volumeLevel
                    svc.engine.userMuted = svc.muted
                }
            } else if (!svc._sessionRestored) {
                svc._sessionRestored = true
                svc._lastExternalPlaylist = svc.externalActivePlaylist
                svc.shuffle = !!svc.defaultShuffle
                svc.repeatMode = svc.defaultRepeatMode || "all"
            }
            const preferred = svc.currentPlaylistId || sessionPlId
            const found = data.playlists.find(p => p.id === preferred)
            const chosen = found ? found.id : (data.playlists.length > 0 ? data.playlists[0].id : "__folder__")
            if (data.needsIndexSync) {
                svc.startBackgroundIndexScan()
            }
            svc.loadPlaylistById(chosen, false)
            svc.refreshGenres()
        } else {
            svc.statusMessage = svc.tr("musicService.libraryReadError", null, "Impossible de lire la bibliothèque.")
        }
    }

    function _applyLoadResult(data, autoPlayFirst) {
        if (data && data.ok && Array.isArray(data.tracks)) {
            const prevPath = svc.currentTrack ? svc.currentTrack.path : ""
            svc.currentPlaylistId = data.playlistId || svc.currentPlaylistId
            svc.currentPlaylistName = data.name || ""
            svc.currentPlaylistEditable = !!data.editable
            svc.currentPlaylistIsSmart = !!data.isSmart || MusicLogic.isSmartPlaylistId(svc.currentPlaylistId)
            svc.currentPlaylistDuration = Number(data.totalDuration) || 0
            if (Array.isArray(data.favoritesPaths))
                svc.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
            if (data.editable && svc.currentPlaylistId) svc.lastTargetPlaylistId = svc.currentPlaylistId
            if (svc.currentPlaylistId === "__folder__") svc.libraryTracks = data.tracks
            svc.tracks = data.tracks
            svc._tracksPages = ({})
            svc.loadedTracksCount = data.tracks.length
            svc.tracksPagesRev++
            svc.totalTracksCount = data.tracks.length
            svc.tracksBaseOffset = 0
            svc.tracksActiveLetter = ""
            svc.hasMoreTracks = false
            svc.loadingTracksView = false
            svc.indexedGroups = []
            svc._groupsPages = ({})
            svc.loadedGroupsCount = 0
            svc.groupsPagesRev++
            svc.totalGroupsCount = 0
            svc.groupsBaseOffset = 0
            svc.groupsActiveLetter = ""
            svc.hasMoreGroups = false
            svc.indexedGroupTracks = []
            svc.selectedGroupMeta = null
            svc.statusMessage = ""
            svc.tracksModelReset()
            svc.groupsModelReset()

            // Session resume: position on last played track + album/folder group + timestamp (paused)
            if (svc._pendingResumeTrackPath.length > 0) {
                const resumePath = svc._pendingResumeTrackPath
                const resumeObj = svc._pendingResumeTrackObj
                const resumePos = svc._pendingResumePositionMs
                svc._pendingResumeTrackPath = ""
                svc._pendingResumeTrackObj = null
                svc._pendingResumePositionMs = 0
                const resumedIdx = data.tracks.findIndex(t => t && t.path === resumePath)
                if (resumedIdx >= 0) {
                    svc.currentIndex = resumedIdx
                    svc.activeQueuedTrack = null
                    svc._restoredPreviewPosMs = resumePos
                    const tr = data.tracks[resumedIdx]
                    if (svc.viewMode !== "tracks" && !svc.selectedGroupKey)
                        svc.selectedGroupKey = MusicLogic.findGroupKeyForTrack(data.tracks, tr, svc.viewMode)
                    if (svc.viewMode !== "tracks" && svc.selectedGroupKey) {
                        const groups = svc.viewMode === "folders"
                            ? MusicLogic.groupTracksByFolder(data.tracks, "")
                            : (svc.viewMode === "artists"
                                ? MusicLogic.groupTracksByArtist(data.tracks, "")
                                : MusicLogic.groupTracksByAlbum(data.tracks, ""))
                        const grp = groups.find(g => g && g.key === svc.selectedGroupKey)
                        if (grp && Array.isArray(grp.tracks) && grp.tracks.length > 0) {
                            const gIdx = grp.tracks.findIndex(t => t && t.path === resumePath)
                            if (gIdx >= 0) {
                                svc._groupContextTracks = grp.tracks.slice()
                                svc._groupContextIndex = gIdx
                                svc._groupShuffleOrder = svc.shuffle ? MusicLogic.buildShuffleOrder(grp.tracks.length, gIdx) : []
                            }
                        }
                    }
                    svc._pendingResumeGroupRestore = false
                    svc.requestWaveformFor(tr)
                    if (svc.engine && tr && tr.url)
                        svc.engine.loadAtPosition(tr.url, resumePos, false)
                    if (svc.shuffle) svc.rebuildShuffle()
                    svc.waveformFrameTick()
                    svc.trackFocusRequested()
                    return
                } else if (resumeObj && resumeObj.url) {
                    svc.activeQueuedTrack = resumeObj
                    svc._restoredPreviewPosMs = resumePos
                    svc.requestWaveformFor(resumeObj)
                    if (svc.engine) svc.engine.loadAtPosition(resumeObj.url, resumePos, false)
                    svc.waveformFrameTick()
                    return
                }
            }

            const kept = prevPath ? data.tracks.findIndex(t => t && t.path === prevPath) : -1
            if (kept >= 0) {
                svc.currentIndex = kept
                svc.trackFocusRequested()
            } else if (data.tracks.length > 0) {
                svc.currentIndex = 0
                if (autoPlayFirst) svc.playIndex(0, true)
                else svc.requestWaveformFor(data.tracks[0])
            } else {
                svc.currentIndex = -1
            }
            if (svc.shuffle) svc.rebuildShuffle()
        } else {
            svc.statusMessage = svc.tr("musicService.playlistLoadError", null, "Erreur chargement playlist.")
        }
    }

    // Dedicated streaming Process controller for long background jobs (scan-index & enrich-batch).
    MusicMod.MusicJobsController {
        id: jobsController
        svc: svc
    }

    function _applyEnrichTrackResult(data, usedFingerprint) {
        svc.enrichingSingleTrack = false
        if (data && data.ok) {
            if (data.matched) {
                const src = data.source ? (" (" + data.source + ")") : ""
                const label = [data.artist || "", data.title || ""].filter(Boolean).join(" — ")
                svc.showFeedback(svc.tr("musicService.trackEnriched", { source: src, detail: label ? (" : " + label) : "" }, "Piste enrichie" + src + (label ? (" : " + label) : "")))
                svc.refreshLibrary()
                svc.notifySharedLibraryChanged()
            } else {
                svc.showFeedback(usedFingerprint
                    ? svc.tr("musicService.fingerprintUnmatched", null, "Empreinte non reconnue sur AcoustID.")
                    : svc.tr("musicService.noOnlineMatch", null, "Aucune correspondance en ligne."))
            }
        } else if (data && data.error === "missing-acoustid-key") {
            svc.showFeedback(svc.tr("musicService.missingAcoustidKey", null, "Clé API AcoustID requise (Studio → Enrichissement en ligne)."))
        } else if (data && data.error === "fpcalc-unavailable") {
            svc.showFeedback(svc.tr("musicService.fpcalcUnavailable", null, "Outil fpcalc absent (installer chromaprint)."))
        } else if (data && data.error) {
            svc.showFeedback(svc.tr("musicService.enrichmentFailed", { error: data.error }, "Enrichissement impossible : " + data.error))
        }
        svc.enrichFinished()
    }

    function _applyQueryTracksResult(data, appendMode, jumpMode, autoPlayFirst) {
        svc.loadingMoreTracks = false
        svc.loadingTracksView = false
        if (!data || !data.ok || !Array.isArray(data.tracks)) return
        const prevPath = svc.currentTrack ? svc.currentTrack.path : ""
        svc.currentPlaylistId = data.playlistId || svc.currentPlaylistId
        svc.currentPlaylistName = data.name || svc.currentPlaylistName
        svc.currentPlaylistEditable = false
        svc.currentPlaylistIsSmart = !!data.isSmart
        svc.currentPlaylistDuration = Number(data.totalDuration) || 0
        svc.totalTracksCount = Number(data.totalCount) || 0
        svc.hasMoreTracks = !!data.hasMore
        if (Array.isArray(data.favoritesPaths))
            svc.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
        svc.statusMessage = ""

        const pageOff = Number(data.offset) || 0
        const pageIdx = Math.floor(pageOff / svc.tracksPageSize)

        if (appendMode) {
            svc._storeTracksPage(pageIdx, data.tracks)
            if (svc._pendingAutoPlayIndex >= 0) {
                const targetPlay = svc._pendingAutoPlayIndex
                const trReady = svc.trackAt(targetPlay)
                if (trReady) {
                    svc._pendingAutoPlayIndex = -1
                    svc.playIndex(targetPlay, true)
                }
            }
            return
        }

        if (jumpMode) {
            const sortChanged = data.sortMode && data.sortMode !== svc.sortMode
            if (sortChanged) {
                svc.sortMode = data.sortMode
                svc._tracksPages = ({})
                svc.loadedTracksCount = 0
            }
            svc.tracksBaseOffset = 0
            svc.tracksActiveLetter = String(data.letter || "")
            svc._storeTracksPage(pageIdx, data.tracks)
            const jIdx = (typeof data.jumpIndex === "number" && data.jumpIndex >= 0) ? data.jumpIndex : pageOff
            svc.jumpTracksToIndex(jIdx)
            return
        }

        svc.tracksBaseOffset = 0
        svc.tracksActiveLetter = ""
        svc._tracksPages = ({})
        svc.loadedTracksCount = 0
        svc._storeTracksPage(pageIdx, data.tracks)
        svc.tracks = data.tracks
        if (svc.currentPlaylistId === "__folder__" && !svc.activeSearchQuery && pageIdx === 0)
            svc.libraryTracks = data.tracks
        svc.tracksModelReset()

        // Session resume on 50K+ indexed library (even if resumed track is beyond page 0!)
        if (svc._pendingResumeTrackPath.length > 0) {
            const resumePath = svc._pendingResumeTrackPath
            const resumeObj = svc._pendingResumeTrackObj
            const resumePos = svc._pendingResumePositionMs
            svc._pendingResumeTrackPath = ""
            svc._pendingResumeTrackObj = null
            svc._pendingResumePositionMs = 0
            const resumedIdx = data.tracks.findIndex(t => t && t.path === resumePath)
            if (resumedIdx >= 0) {
                svc.currentIndex = resumedIdx
                svc.activeQueuedTrack = null
                svc._restoredPreviewPosMs = resumePos
                const tr = data.tracks[resumedIdx]
                svc.requestWaveformFor(tr)
                if (svc.engine && tr && tr.url)
                    svc.engine.loadAtPosition(tr.url, resumePos, false)
                if (svc.shuffle) svc.rebuildShuffle()
                svc.waveformFrameTick()
                svc.trackFocusRequested()
            } else if (resumeObj && resumeObj.url) {
                svc.currentIndex = -1
                svc.activeQueuedTrack = resumeObj
                svc._restoredPreviewPosMs = resumePos
                svc.requestWaveformFor(resumeObj)
                if (svc.engine) svc.engine.loadAtPosition(resumeObj.url, resumePos, false)
                if (svc.shuffle) svc.rebuildShuffle()
                svc.waveformFrameTick()
            }
            if (svc.viewMode !== "tracks") {
                svc.loadIndexedGroups(false)
                if (svc.selectedGroupKey) svc.loadIndexedGroupTracks(svc.selectedGroupKey)
            }
            return
        }

        const kept = prevPath ? data.tracks.findIndex(t => t && t.path === prevPath) : -1
        if (kept >= 0) {
            svc.currentIndex = kept
            svc.trackFocusRequested()
        } else if (data.tracks.length > 0 && !svc.activeQueuedTrack) {
            svc.currentIndex = 0
            if (autoPlayFirst) svc.playIndex(0, true)
            else svc.requestWaveformFor(data.tracks[0])
        } else if (data.tracks.length === 0) {
            svc.currentIndex = -1
        }
        if (svc.shuffle) svc.rebuildShuffle()
        if (svc.viewMode !== "tracks") {
            svc.loadIndexedGroups(false)
            if (svc.selectedGroupKey) svc.loadIndexedGroupTracks(svc.selectedGroupKey)
        }
    }

    Timer {
        id: trackPageFetchTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (svc._wantedTrackPage >= 0 && !svc._tracksBusy) {
                const p = svc._wantedTrackPage
                svc._wantedTrackPage = -1
                if (!svc._tracksPages[p]) svc._fetchTracksPageNow(p)
            }
        }
    }

    function _applyQueryGroupsResult(data, appendMode, jumpMode) {
        svc.loadingMoreGroups = false
        svc.loadingGroupsView = false
        if (!data || !data.ok || !Array.isArray(data.groups)) return
        svc.totalGroupsCount = Number(data.totalCount) || 0
        svc.hasMoreGroups = !!data.hasMore
        const pageOff = Number(data.offset) || 0
        const pageIdx = Math.floor(pageOff / svc.groupsPageSize)

        if (appendMode) {
            svc._storeGroupsPage(pageIdx, data.groups)
        } else if (jumpMode) {
            svc.groupsBaseOffset = 0
            svc.groupsActiveLetter = String(data.letter || "")
            svc._storeGroupsPage(pageIdx, data.groups)
            const jIdx = (typeof data.jumpIndex === "number" && data.jumpIndex >= 0) ? data.jumpIndex : pageOff
            svc.jumpGroupsToIndex(jIdx)
        } else {
            svc.groupsBaseOffset = 0
            svc.groupsActiveLetter = ""
            svc._groupsPages = ({})
            svc.loadedGroupsCount = 0
            svc._storeGroupsPage(pageIdx, data.groups)
            svc.indexedGroups = data.groups
            svc.groupsModelReset()
        }
        svc._saveCurrentGroupsCache()
    }

    Timer {
        id: groupPageFetchTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (svc._wantedGroupPage >= 0 && !svc._groupsBusy) {
                const p = svc._wantedGroupPage
                svc._wantedGroupPage = -1
                if (!svc._groupsPages[p]) svc._fetchGroupsPageNow(p)
            }
        }
    }

    function _applyQueryGroupTracksResult(data, autoPlayOnLoad) {
        svc.loadingGroupDetail = false
        if (!data || !data.ok || !Array.isArray(data.tracks)) return
        svc.indexedGroupTracks = data.tracks
        if (svc.selectedGroupKey && data.groupKey === svc.selectedGroupKey) {
            let cov = ""
            for (let i = 0; i < data.tracks.length; i++) {
                if (data.tracks[i] && data.tracks[i].coverUrl) {
                    if (data.tracks[i].coverSource === "manual") { cov = data.tracks[i].coverUrl; break }
                    if (!cov) cov = data.tracks[i].coverUrl
                }
            }
            const existingMeta = (svc.selectedGroupMeta && svc.selectedGroupMeta.key === data.groupKey)
                ? svc.selectedGroupMeta
                : svc.findCachedGroupByKey(data.groupKey)
            if (existingMeta) {
                if (!cov) cov = existingMeta.coverUrl || ""
                svc.selectedGroupMeta = Object.assign({}, existingMeta, {
                    count: Number(data.count) || data.tracks.length,
                    totalDuration: Number(data.totalDuration) || 0,
                    coverUrl: cov
                })
            } else if (data.tracks.length > 0) {
                const first = data.tracks[0]
                const gMode = data.mode || svc.viewMode || "albums"
                const fDir = first.folderPath || MusicLogic.parentFolderPath(first.path || "")
                const title = gMode === "folders"
                    ? (MusicLogic.folderBaseName(fDir) || "Dossier")
                    : (gMode === "artists"
                        ? (first.albumArtist || first.artist || "Artiste inconnu")
                        : (first.album || MusicLogic.folderBaseName(fDir) || "Album"))
                svc.selectedGroupMeta = {
                    key: data.groupKey,
                    mode: gMode,
                    title: title,
                    subtitle: gMode === "artists" ? "" : (first.albumArtist || first.artist || ""),
                    folderPath: gMode === "artists" ? "" : fDir,
                    coverUrl: cov,
                    count: Number(data.count) || data.tracks.length,
                    totalDuration: Number(data.totalDuration) || 0,
                    allLossless: data.tracks.every(t => t && t.lossless)
                }
            }
            if (svc._pendingResumeGroupRestore) {
                svc._pendingResumeGroupRestore = false
                const curPath = svc.currentTrack ? svc.currentTrack.path : ""
                const gIdx = curPath ? data.tracks.findIndex(t => t && t.path === curPath) : -1
                if (gIdx >= 0) {
                    svc._groupContextTracks = data.tracks.slice()
                    svc._groupContextIndex = gIdx
                    svc._groupShuffleOrder = svc.shuffle ? MusicLogic.buildShuffleOrder(data.tracks.length, gIdx) : []
                    svc.activeQueuedTrack = data.tracks[gIdx]
                }
            }
        }
        svc._saveCurrentGroupsCache()
        if (autoPlayOnLoad && data.tracks.length > 0) svc.playGroupTracks(data.tracks, 0)
        svc.trackFocusRequested()
    }

    Timer {
        id: searchDebounceTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!svc.isIndexedPlaylist) return
            svc.loadIndexedTracks(false, false)
            if (svc.viewMode !== "tracks") svc.loadIndexedGroups(false)
        }
    }

    function _applyRandomResult(data) {
        if (!data || !data.ok || !Array.isArray(data.tracks)) {
            svc._pendingRandomPlay = false
            return
        }
        const curPath = svc.currentTrack ? svc.currentTrack.path : ""
        const existing = {}
        const nextBuf = Array.isArray(svc._randomBuffer) ? svc._randomBuffer.slice() : []
        for (let i = 0; i < nextBuf.length; i++) {
            if (nextBuf[i] && nextBuf[i].path) existing[nextBuf[i].path] = true
        }
        for (let i = 0; i < data.tracks.length; i++) {
            const tr = data.tracks[i]
            if (!tr || !tr.path || !tr.url) continue
            if (tr.path === curPath && data.tracks.length > 1) continue
            if (existing[tr.path]) continue
            existing[tr.path] = true
            nextBuf.push(tr)
        }
        svc._randomBuffer = nextBuf
        if (svc._pendingRandomPlay) {
            svc._pendingRandomPlay = false
            if (svc._randomBuffer.length > 0) svc._playNextFromRandomBuffer()
        }
    }

    Timer {
        id: sessionSaveTimer
        interval: 4000
        repeat: true
        running: svc.enabled && svc.resumeSession && svc.isPlaying
        onTriggered: svc.flushSessionState()
    }

    Timer {
        id: sessionDebounceTimer
        interval: 500
        repeat: false
        onTriggered: svc.flushSessionState()
    }

    function scheduleSaveSession(immediate) {
        if (!enabled || !resumeSession || !_sessionRestored) return
        if (immediate) {
            sessionDebounceTimer.stop()
            flushSessionState()
        } else {
            sessionDebounceTimer.restart()
        }
    }

    function flushSessionState() {
        if (!resumeSession || !_sessionRestored) return
        const payload = {
            playlistId: currentPlaylistId || "",
            trackPath: (currentTrack && currentTrack.path) ? currentTrack.path : "",
            positionMs: Math.max(0, Math.round(positionMs || 0)),
            viewMode: viewMode || "tracks",
            selectedGroupKey: selectedGroupKey || "",
            sortMode: sortMode || "custom",
            volume: Math.round(volumeLevel * 100),
            muted: !!muted,
            shuffle: !!shuffle,
            repeatMode: repeatMode || "all",
            queuePaths: (playQueue || []).map(t => t && t.path ? t.path : "").filter(Boolean),
            dockPosX: dockPosX,
            dockPosY: dockPosY,
            updatedAt: Math.floor(Date.now() / 1000)
        }
        if (_sessionSaveBusy) {
            _sessionSaveDirty = true
            return
        }
        _sessionSaveBusy = true
        backendClient.callLatest("save-state", "save-state", [], payload, function() {
            svc._sessionSaveBusy = false
            if (svc._sessionSaveDirty) {
                svc._sessionSaveDirty = false
                svc.flushSessionState()
            }
        })
    }

    function reloadForProfile() {
        if (engine) engine.stop()
        skipBrokenTimer.stop()
        sessionDebounceTimer.stop()
        _sessionRestored = false
        _pendingResumeTrackPath = ""
        _pendingResumePositionMs = 0
        _restoredPreviewPosMs = 0
        _groupsViewCache = ({})
        _scrollPositions = ({})
        _randomBuffer = []
        _randomHistory = []
        _pendingRandomPlay = false
        _groupContextTracks = []
        _groupContextIndex = -1
        _groupShuffleOrder = []
        tracksBaseOffset = 0
        tracksActiveLetter = ""
        groupsBaseOffset = 0
        groupsActiveLetter = ""
        currentPlaylistId = ""
        currentPlaylistName = ""
        currentPlaylistEditable = false
        currentPlaylistIsSmart = false
        currentPlaylistDuration = 0
        playlists = []
        tracks = []
        libraryTracks = []
        favoritesMap = ({})
        playQueue = []
        activeQueuedTrack = null
        currentIndex = -1
        viewMode = "tracks"
        selectedGroupKey = ""
        sortMode = "custom"
        waveformForPath = ""
        waveformBars = MusicLogic.demoWaveform(96)
        statusMessage = ""
        feedbackMessage = ""
        libraryLoaded = false
        if (enabled) refreshLibrary()
    }

    // --- Library & playlist commands ---
    function startBackgroundIndexScan() {
        jobsController.startIndexScan()
    }

    function cancelIndexScan() {
        jobsController.cancelIndexScan()
    }

    function startBatchEnrich(limit, force) {
        jobsController.startBatchEnrich(limit, force)
    }

    function cancelEnrich() {
        jobsController.cancelEnrich()
    }

    function cancelBackgroundWork() {
        if (indexing) cancelIndexScan()
        else if (enriching) cancelEnrich()
    }

    function enrichSingleTrack(trackPath, useFingerprint) {
        if (!trackPath || enrichingSingleTrack) return
        const fp = !!useFingerprint
        enrichingSingleTrack = true
        showFeedback(fp
            ? tr("musicService.analyzingFingerprint", null, "Analyse empreinte audio (fpcalc / AcoustID)…")
            : tr("musicService.searchingOnline", null, "Recherche en ligne (jaquette & genre)…"))
        let args = [trackPath]
        if (fp) args.push("--fingerprint")
        backendClient.call("enrich-track", args, null, function(data) {
            svc._applyEnrichTrackResult(data, fp)
        })
    }

    function fetchCoverCandidates(trackPath, includeOnline) {
        if (!trackPath) return
        svc.coverPickerTrackPath = trackPath
        svc.coverCandidatesLoading = true
        svc.coverLocalCandidates = []
        svc.coverOnlineCandidates = []
        let args = [trackPath]
        if (includeOnline === false) args.push("--local-only")
        backendClient.call("cover-candidates", args, null, function(data) {
            svc.coverCandidatesLoading = false
            if (data && data.ok) {
                svc.coverPickerFolderPath = data.folderPath || ""
                svc.coverPickerAlbum = data.albumTitle || ""
                svc.coverPickerArtist = data.artistName || ""
                svc.coverPickerCurrentPath = data.currentCoverPath || ""
                svc.coverLocalCandidates = Array.isArray(data.localCandidates) ? data.localCandidates : []
                svc.coverOnlineCandidates = Array.isArray(data.onlineCandidates) ? data.onlineCandidates : []
            } else if (data && data.error) {
                svc.showFeedback(svc.tr("musicService.coverCandidatesFailed", { error: data.error }, "Impossible de lister les jaquettes : " + data.error))
            }
        })
    }

    function applyAlbumCover(trackPath, mode, value, onDone) {
        if (!trackPath || svc.coverApplying) return
        svc.coverApplying = true
        let args = [trackPath, mode]
        if (value !== undefined && value !== null && String(value).length > 0)
            args.push(String(value))
        backendClient.call("set-album-cover", args, null, function(data) {
            svc.coverApplying = false
            if (data && data.ok) {
                svc.coverPickerCurrentPath = data.coverPath || ""
                // Immediately refresh currentTrack cover URLs if currently playing track belongs to this album
                if (svc.currentTrack && svc.currentTrack.path) {
                    if (svc.currentTrack.path === trackPath || (svc.currentTrack.album && svc.currentTrack.album === svc.coverPickerAlbum)) {
                        const updatedCur = Object.assign({}, svc.currentTrack, {
                            coverPath: data.coverPath || "",
                            coverUrl: data.coverUrl || "",
                            coverFullUrl: data.coverFullUrl || data.coverUrl || "",
                            coverSource: data.coverSource || ""
                        })
                        if (svc.activeQueuedTrack && svc.activeQueuedTrack.path === svc.currentTrack.path) {
                            svc.activeQueuedTrack = updatedCur
                        } else {
                            svc.activeTrackObj = updatedCur
                        }
                    }
                }
                svc.showFeedback(data.reset
                    ? svc.tr("musicService.coverResetOk", null, "Jaquette réinitialisée en mode automatique.")
                    : svc.tr("musicService.coverAppliedOk", null, "Jaquette mise à jour pour l’album."))
                svc.refreshLibrary()
                svc.notifySharedLibraryChanged()
                if (typeof onDone === "function") onDone(true)
            } else {
                const err = (data && data.error) ? data.error : "unknown"
                svc.showFeedback(svc.tr("musicService.coverApplyFailed", { error: err }, "Impossible d’appliquer la jaquette : " + err))
                if (typeof onDone === "function") onDone(false)
            }
        })
    }

    function pickLocalCoverFile(startDir, trackPath, onDone) {
        const dir = startDir || svc.coverPickerFolderPath || svc.effectiveFolder || ""
        const targetTrack = trackPath || svc.coverPickerTrackPath || ""
        if (svc.fileBrowser && typeof svc.fileBrowser.open === "function") {
            svc.fileBrowser.open({
                target: "deck",
                mode: "file",
                title: svc.tr("music.coverPickerBrowseLocalTitle", null, "Choisir une jaquette (image locale)"),
                startDir: dir,
                extensions: [".jpg", ".jpeg", ".png", ".webp", ".bmp", ".gif"],
                thumbnails: true,
                contextKey: "music_cover"
            }, function(paths) {
                if (Array.isArray(paths) && paths.length > 0 && paths[0]) {
                    svc.applyAlbumCover(targetTrack, "local", paths[0], onDone)
                }
            })
            return
        }
        jobsController.pickLocalCoverFile(dir, targetTrack, onDone)
    }

    // Sparse bidirectional page cache accessors (O(1) lookup, never resets ListView/GridView)
    function _storeTracksPage(pageIdx, items) {
        const next = Object.assign({}, _tracksPages)
        next[pageIdx] = items || []
        _tracksPages = next
        let cnt = 0
        for (const k in next) {
            if (Array.isArray(next[k])) cnt += next[k].length
        }
        loadedTracksCount = cnt
        tracksPagesRev++
    }

    function _storeGroupsPage(pageIdx, items) {
        const next = Object.assign({}, _groupsPages)
        next[pageIdx] = items || []
        _groupsPages = next
        let cnt = 0
        for (const k in next) {
            if (Array.isArray(next[k])) cnt += next[k].length
        }
        loadedGroupsCount = cnt
        groupsPagesRev++
    }

    function trackAt(idx) {
        if (idx < 0) return null
        if (!isIndexedPlaylist) return (Array.isArray(tracks) && idx < tracks.length) ? tracks[idx] : null
        const p = Math.floor(idx / tracksPageSize)
        const arr = _tracksPages[p]
        if (Array.isArray(arr)) {
            const localIdx = idx - p * tracksPageSize
            if (localIdx >= 0 && localIdx < arr.length) return arr[localIdx]
        }
        if (Array.isArray(tracks) && idx < tracks.length) return tracks[idx]
        return null
    }

    function groupAt(idx) {
        if (idx < 0) return null
        const p = Math.floor(idx / groupsPageSize)
        const arr = _groupsPages[p]
        if (Array.isArray(arr)) {
            const localIdx = idx - p * groupsPageSize
            if (localIdx >= 0 && localIdx < arr.length) return arr[localIdx]
        }
        if (Array.isArray(indexedGroups) && idx < indexedGroups.length) return indexedGroups[idx]
        return null
    }

    function findCachedGroupByKey(key) {
        if (!key) return null
        if (selectedGroupMeta && selectedGroupMeta.key === key) return selectedGroupMeta
        for (const p in _groupsPages) {
            const arr = _groupsPages[p]
            if (!Array.isArray(arr)) continue
            for (let i = 0; i < arr.length; i++) {
                if (arr[i] && arr[i].key === key) return arr[i]
            }
        }
        if (Array.isArray(indexedGroups)) {
            const found = indexedGroups.find(item => item && item.key === key)
            if (found) return found
        }
        return null
    }

    function ensureTrackPage(pageIdx) {
        if (!enabled || !isIndexedPlaylist || pageIdx < 0) return
        if (pageIdx * tracksPageSize >= totalTracksCount && totalTracksCount > 0) return
        if (_tracksPages[pageIdx]) return
        if (_tracksBusy && _tracksAppendBusy && _tracksRequestedPage === pageIdx) return
        _wantedTrackPage = pageIdx
        if (!_tracksBusy && !trackPageFetchTimer.running) trackPageFetchTimer.start()
    }

    function ensureGroupPage(pageIdx) {
        if (!enabled || !isIndexedPlaylist || viewMode === "tracks" || pageIdx < 0) return
        if (pageIdx * groupsPageSize >= totalGroupsCount && totalGroupsCount > 0) return
        if (_groupsPages[pageIdx]) return
        if (_groupsBusy && _groupsAppendBusy && _groupsRequestedPage === pageIdx) return
        _wantedGroupPage = pageIdx
        if (!_groupsBusy && !groupPageFetchTimer.running) groupPageFetchTimer.start()
    }

    function _appendFilterFlags(args) {
        if (hdOnlyFilter) args.push("--hd")
        if (genreFilter && genreFilter.length > 0) args.push("--genre", genreFilter)
        return args
    }

    function _fetchTracksPageNow(pageIdx) {
        if (!enabled || !isIndexedPlaylist || pageIdx < 0) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const off = pageIdx * tracksPageSize
        _tracksBusy = true
        _tracksAppendBusy = true
        _tracksRequestedPage = pageIdx
        loadingMoreTracks = true
        backendClient.call("query-tracks", _appendFilterFlags([
            plId, String(off), String(tracksPageSize), sortMode || "custom", activeSearchQuery || "", effectiveFolder
        ]), null, function(data) {
            svc._tracksBusy = false
            svc._tracksAppendBusy = false
            svc._applyQueryTracksResult(data, true, false, false)
            if (svc._wantedTrackPage >= 0 && !svc._tracksPages[svc._wantedTrackPage]) {
                const nextP = svc._wantedTrackPage
                svc._wantedTrackPage = -1
                svc._fetchTracksPageNow(nextP)
            }
        })
    }

    function _fetchGroupsPageNow(pageIdx) {
        if (!enabled || !isIndexedPlaylist || viewMode === "tracks" || pageIdx < 0) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const off = pageIdx * groupsPageSize
        _groupsBusy = true
        _groupsAppendBusy = true
        _groupsRequestedPage = pageIdx
        loadingMoreGroups = true
        backendClient.call("query-groups", _appendFilterFlags([
            plId, viewMode, String(off), String(groupsPageSize), activeSearchQuery || "", effectiveFolder
        ]), null, function(data) {
            svc._groupsBusy = false
            svc._groupsAppendBusy = false
            svc._applyQueryGroupsResult(data, true, false)
            if (svc._wantedGroupPage >= 0 && !svc._groupsPages[svc._wantedGroupPage]) {
                const nextP = svc._wantedGroupPage
                svc._wantedGroupPage = -1
                svc._fetchGroupsPageNow(nextP)
            }
        })
    }

    // M1 view cache & scroll position memory across Albums <-> Artists <-> Folders <-> Tracks <-> Detail
    function _groupsCacheKey(mode) {
        return (currentPlaylistId || "__folder__") + "|" + (activeSearchQuery || "") + "|" + (hdOnlyFilter ? "1" : "0") + "|" + (genreFilter || "") + "|" + (mode || viewMode)
    }

    function saveScrollPosition(key, y) {
        if (!key || typeof y !== "number" || !isFinite(y)) return
        _scrollPositions[key] = Math.max(0, y)
    }

    function getScrollPosition(key) {
        if (!key || !_scrollPositions || !(key in _scrollPositions)) return 0
        return Number(_scrollPositions[key]) || 0
    }

    function _saveCurrentGroupsCache() {
        if (!isIndexedPlaylist || (viewMode !== "albums" && viewMode !== "artists" && viewMode !== "folders")) return
        if (totalGroupsCount <= 0 && loadedGroupsCount <= 0) return
        _groupsViewCache[_groupsCacheKey(viewMode)] = {
            pages: Object.assign({}, _groupsPages),
            items: indexedGroups.slice(),
            totalCount: totalGroupsCount,
            loadedCount: loadedGroupsCount,
            hasMore: hasMoreGroups,
            activeLetter: groupsActiveLetter,
            selectedGroupKey: selectedGroupKey,
            selectedGroupMeta: selectedGroupMeta,
            groupTracks: Array.isArray(indexedGroupTracks) ? indexedGroupTracks.slice() : []
        }
    }

    function _restoreGroupsCache(mode) {
        if (!isIndexedPlaylist || (mode !== "albums" && mode !== "artists" && mode !== "folders")) return false
        const entry = _groupsViewCache[_groupsCacheKey(mode)]
        if (!entry || (entry.totalCount <= 0 && (!entry.items || entry.items.length === 0))) return false
        _groupsPages = Object.assign({}, entry.pages || ({}))
        indexedGroups = Array.isArray(entry.items) ? entry.items : []
        totalGroupsCount = entry.totalCount || indexedGroups.length
        loadedGroupsCount = entry.loadedCount || indexedGroups.length
        hasMoreGroups = !!entry.hasMore
        groupsBaseOffset = 0
        groupsActiveLetter = entry.activeLetter || ""
        selectedGroupKey = entry.selectedGroupKey || ""
        selectedGroupMeta = entry.selectedGroupMeta || null
        indexedGroupTracks = Array.isArray(entry.groupTracks) ? entry.groupTracks : []
        groupsPagesRev++
        groupsModelReset()
        return true
    }

    function _invalidateViewCache() {
        _groupsViewCache = ({})
    }

    function refreshLibrary() {
        if (!enabled) return
        libraryLoaded = true
        _invalidateViewCache()
        if (_listBusy) { _listPendingRefresh = true; return }
        _listBusy = true
        backendClient.callLatest("list", "list", [effectiveFolder, "--fast"], null, function(data) {
            svc._listBusy = false
            svc._applyListResult(data)
            if (svc._listPendingRefresh) {
                svc._listPendingRefresh = false
                svc.refreshLibrary()
            }
        })
    }

    function rescanLibrary() {
        if (!enabled) return
        startBackgroundIndexScan()
    }

    function loadIndexedTracks(append, autoPlay, letter) {
        if (!enabled) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        if (append) {
            const nextPage = Math.floor(loadedTracksCount / tracksPageSize)
            ensureTrackPage(nextPage)
            return
        }
        const jumpMode = !!letter
        const autoPlayFirst = !!autoPlay
        _tracksBusy = true
        _tracksAppendBusy = false
        _tracksRequestedPage = 0
        loadingTracksView = true
        let args = _appendFilterFlags([
            plId, "0", String(tracksPageSize), sortMode || "custom", activeSearchQuery || "", effectiveFolder
        ])
        if (letter) args.push("--letter", String(letter))
        backendClient.callLatest("query-tracks-view", "query-tracks", args, null, function(data) {
            svc._tracksBusy = false
            svc._applyQueryTracksResult(data, false, jumpMode, autoPlayFirst)
            if (svc._wantedTrackPage >= 0 && !svc._tracksPages[svc._wantedTrackPage]) {
                const nextP = svc._wantedTrackPage
                svc._wantedTrackPage = -1
                svc._fetchTracksPageNow(nextP)
            }
        })
    }

    function loadMoreTracks() {
        if (!isIndexedPlaylist || loadingMoreTracks || loadingTracksView) return
        const nextPage = Math.floor(loadedTracksCount / tracksPageSize)
        ensureTrackPage(nextPage)
    }

    function loadIndexedGroups(append, letter) {
        if (!enabled || !isIndexedPlaylist || viewMode === "tracks") return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        if (append) {
            const nextPage = Math.floor(loadedGroupsCount / groupsPageSize)
            ensureGroupPage(nextPage)
            return
        }
        const jumpMode = !!letter
        _groupsBusy = true
        _groupsAppendBusy = false
        _groupsRequestedPage = 0
        loadingGroupsView = true
        let args = _appendFilterFlags([
            plId, viewMode, "0", String(groupsPageSize), activeSearchQuery || "", effectiveFolder
        ])
        if (letter) args.push("--letter", String(letter))
        backendClient.callLatest("query-groups-view", "query-groups", args, null, function(data) {
            svc._groupsBusy = false
            svc._applyQueryGroupsResult(data, false, jumpMode)
            if (svc._wantedGroupPage >= 0 && !svc._groupsPages[svc._wantedGroupPage]) {
                const nextP = svc._wantedGroupPage
                svc._wantedGroupPage = -1
                svc._fetchGroupsPageNow(nextP)
            }
        })
    }

    function loadMoreGroups() {
        if (!isIndexedPlaylist || loadingMoreGroups || loadingGroupsView) return
        const nextPage = Math.floor(loadedGroupsCount / groupsPageSize)
        ensureGroupPage(nextPage)
    }

    // P3: Move directly to the first item starting with `letter` WITHOUT filtering (full bidirectional scroll stays active)
    function jumpToLetter(letter) {
        const l = String(letter || "").trim().toUpperCase()
        if (!l || !isIndexedPlaylist) return
        if (viewMode === "tracks") {
            tracksActiveLetter = l
            if (l === "#" && (sortMode === "title" || sortMode === "artist" || sortMode === "album") && _tracksPages[0]) {
                jumpTracksToIndex(0)
                return
            }
            if (sortMode !== "title" && sortMode !== "artist" && sortMode !== "album") {
                sortMode = "title"
                _tracksPages = ({})
                loadedTracksCount = 0
            }
            loadIndexedTracks(false, false, l)
        } else {
            selectedGroupKey = ""
            selectedGroupMeta = null
            indexedGroupTracks = []
            groupsActiveLetter = l
            if (l === "#" && _groupsPages[0]) {
                jumpGroupsToIndex(0)
                return
            }
            loadIndexedGroups(false, l)
        }
    }

    function loadIndexedGroupTracks(groupKey, autoPlay) {
        if (!enabled || !isIndexedPlaylist || !groupKey || viewMode === "tracks") {
            indexedGroupTracks = []
            return
        }
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const playOnLoad = !!autoPlay
        loadingGroupDetail = true
        backendClient.callLatest("query-group-tracks", "query-group-tracks", _appendFilterFlags([
            plId, viewMode, groupKey, effectiveFolder
        ]), null, function(data) {
            svc._applyQueryGroupTracksResult(data, playOnLoad)
        })
    }

    function refreshGenres() {
        if (!enabled || !isIndexedPlaylist) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        let args = [plId, effectiveFolder]
        if (hdOnlyFilter) args.push("--hd")
        backendClient.callLatest("list-genres", "list-genres", args, null, function(data) {
            if (data && data.ok && Array.isArray(data.genres)) {
                svc.availableGenres = data.genres
            }
        })
    }

    function setHdOnlyFilter(active) {
        const next = !!active
        if (hdOnlyFilter === next) return
        hdOnlyFilter = next
        _invalidateViewCache()
        _randomBuffer = []
        _randomHistory = []
        if (isIndexedPlaylist) {
            loadIndexedTracks(false, false)
            if (viewMode !== "tracks") loadIndexedGroups(false)
            if (selectedGroupKey) loadIndexedGroupTracks(selectedGroupKey, false)
            refreshGenres()
        }
    }

    function setGenreFilter(genreName) {
        const next = String(genreName || "").trim()
        if (genreFilter === next) return
        genreFilter = next
        _invalidateViewCache()
        _randomBuffer = []
        _randomHistory = []
        if (isIndexedPlaylist) {
            loadIndexedTracks(false, false)
            if (viewMode !== "tracks") loadIndexedGroups(false)
            if (selectedGroupKey) loadIndexedGroupTracks(selectedGroupKey, false)
        }
    }

    function playGroupByKey(groupKey) {
        if (!groupKey) return
        selectedGroupKey = groupKey
        if (isIndexedPlaylist) loadIndexedGroupTracks(groupKey, true)
    }

    function setSearchQuery(q) {
        const next = String(q || "")
        if (activeSearchQuery === next) return
        activeSearchQuery = next
        _invalidateViewCache()
        _randomBuffer = []
        _randomHistory = []
        if (isIndexedPlaylist) searchDebounceTimer.restart()
    }

    function ensureLibraryTracksLoaded() {
        if (libraryTracks.length === 0 && !_folderBrowseBusy) {
            _folderBrowseBusy = true
            backendClient.callLatest("folder-browse", "query-tracks", [
                "__folder__", "0", "300", "custom", "", effectiveFolder
            ], null, function(data) {
                svc._folderBrowseBusy = false
                if (data && data.ok && Array.isArray(data.tracks))
                    svc.libraryTracks = data.tracks
            })
        }
    }

    function loadPlaylistById(plId, autoPlay) {
        if (!plId) return
        currentPlaylistId = plId
        if (plId === "__folder__" || plId === "smart:lossless") {
            loadIndexedTracks(false, autoPlay)
            return
        }
        const autoPlayFirst = !!autoPlay
        loadingTracksView = true
        backendClient.callLatest("load-playlist", "load", [plId, effectiveFolder], null, function(data) {
            svc.loadingTracksView = false
            svc._applyLoadResult(data, autoPlayFirst)
        })
    }

    function selectPlaylist(plId) {
        if (!plId) return
        _saveCurrentGroupsCache()
        selectedGroupKey = ""
        _groupContextTracks = []
        _groupContextIndex = -1
        _groupShuffleOrder = []
        _randomBuffer = []
        _randomHistory = []
        tracksBaseOffset = 0
        tracksActiveLetter = ""
        groupsBaseOffset = 0
        groupsActiveLetter = ""
        loadPlaylistById(plId, false)
        scheduleSaveSession(false)
    }

    function runMutation(kind, args) {
        if (_mutateBusy || !Array.isArray(args) || args.length === 0) return
        _mutateBusy = true
        const cmd = String(args[0])
        const rest = args.slice(1)
        backendClient.call(cmd, rest, null, function(data) {
            svc._mutateBusy = false
            if (data && typeof data === "object" && "ok" in data) {
                svc.handleMutationResult(kind, data)
            } else if (kind === "delete" || kind === "toggle-favorite") {
                svc.refreshLibrary()
            }
        })
    }

    function runBatchAdd(playlistId, paths) {
        if (_mutateBusy) return
        _mutateBusy = true
        backendClient.call("add-tracks", [playlistId], { paths: paths }, function(data) {
            svc._mutateBusy = false
            if (data && typeof data === "object" && "ok" in data)
                svc.handleMutationResult("add", data)
        })
    }

    function handleMutationResult(kind, data) {
        if (data.ok) {
            if (kind === "create" || kind === "duplicate") {
                if (data.playlistId) {
                    currentPlaylistId = data.playlistId
                    lastTargetPlaylistId = data.playlistId
                    selectedGroupKey = ""
                }
                if (kind === "duplicate" && data.name)
                    showFeedback(tr("musicService.playlistDuplicated", { name: data.name }, "Dupliquée : « " + data.name + " »"))
                refreshLibrary()
                notifySharedLibraryChanged()
                scheduleSaveSession(false)
            } else if (kind === "rename") {
                if (data.playlistId && data.oldPlaylistId === currentPlaylistId) {
                    currentPlaylistId = data.playlistId
                    currentPlaylistName = data.name || currentPlaylistName
                }
                if (data.name) showFeedback(tr("musicService.playlistRenamed", { name: data.name }, "Renommée : « " + data.name + " »"))
                refreshLibrary()
                notifySharedLibraryChanged()
                scheduleSaveSession(false)
            } else if (kind === "toggle-favorite") {
                if (Array.isArray(data.favoritesPaths))
                    favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
                showFeedback(data.favorited ? tr("musicService.addedToFavorites", null, "Ajoutée aux Favoris") : tr("musicService.removedFromFavorites", null, "Retirée des Favoris"))
                if (currentPlaylistId === data.playlistId)
                    loadPlaylistById(currentPlaylistId, false)
                refreshLibrary()
                notifySharedLibraryChanged()
            } else if (kind === "exclude-folder") {
                showFeedback(tr("musicService.folderHidden", null, "Dossier masqué (réversible dans Studio)"))
                refreshLibrary()
                notifySharedLibraryChanged()
            } else if (kind === "delete") {
                refreshLibrary()
                notifySharedLibraryChanged()
            } else if (kind === "reorder") {
                notifySharedLibraryChanged()
            } else if (kind === "add") {
                const msg = MusicLogic.formatAddFeedback(data.name || "", data.added, data.skippedDuplicates, i18n)
                if (msg) showFeedback(msg)
                if (data.playlistId === currentPlaylistId && (data.added || 0) > 0)
                    loadPlaylistById(currentPlaylistId, false)
                if ((data.added || 0) > 0) {
                    refreshLibrary()
                    notifySharedLibraryChanged()
                }
            } else {
                loadPlaylistById(currentPlaylistId, false)
                refreshLibrary()
                notifySharedLibraryChanged()
            }
        } else if (data.error) {
            if (data.error === "already-exists")
                showFeedback(tr("musicService.playlistExists", null, "Une playlist porte déjà ce nom."))
            else
                statusMessage = tr("musicService.playlistOpError", { error: data.error }, "Opération playlist : " + data.error)
            if (kind === "delete" || kind === "toggle-favorite") refreshLibrary()
        }
    }

    function createPlaylist(name) {
        const trimmed = (name || "").trim()
        if (!trimmed) return
        runMutation("create", ["create", trimmed])
    }

    function commitRenamePlaylist(playlistId, newName) {
        const trimmed = (newName || "").trim()
        if (!playlistId || !trimmed) return
        runMutation("rename", ["rename", playlistId, trimmed])
    }

    function duplicatePlaylist(playlistId) {
        if (!playlistId) return
        runMutation("duplicate", ["duplicate", playlistId, "", effectiveFolder])
    }

    function deleteManagedPlaylist(playlistId) {
        if (!playlistId) return
        playlists = (playlists || []).filter(p => p && p.id !== playlistId)
        if (currentPlaylistId === playlistId) {
            currentPlaylistId = "__folder__"
            selectedGroupKey = ""
        }
        runMutation("delete", ["delete", playlistId])
    }

    function addTracksToPlaylist(playlistId, paths) {
        if (!playlistId || !Array.isArray(paths) || paths.length === 0) return
        const clean = paths.filter(p => typeof p === "string" && p.length > 0)
        if (clean.length === 0) return
        lastTargetPlaylistId = playlistId
        if (clean.length <= 12) runMutation("add", ["add-tracks", playlistId].concat(clean))
        else runBatchAdd(playlistId, clean)
    }

    function removeTrackFromCurrent(origIdx) {
        if (!currentPlaylistEditable || origIdx < 0) return
        runMutation("remove", ["remove-track", currentPlaylistId, String(origIdx)])
    }

    function commitTrackReorder(fromIdx, toIdx) {
        if (fromIdx < 0 || toIdx < 0 || fromIdx === toIdx) return
        const res = MusicLogic.reorderTracks(tracks, fromIdx, toIdx, currentIndex)
        if (!res.changed) return
        tracks = res.tracks
        currentIndex = res.currentIndex
        if (currentPlaylistId === "__folder__") libraryTracks = res.tracks
        if (shuffle) rebuildShuffle()
        runMutation("reorder", ["move-track", currentPlaylistId || "__folder__", String(fromIdx), String(toIdx), effectiveFolder])
    }

    function toggleFavoriteTrack(trackPath) {
        if (!trackPath) return
        const nextMap = Object.assign({}, favoritesMap)
        if (nextMap[trackPath]) delete nextMap[trackPath]
        else nextMap[trackPath] = true
        favoritesMap = nextMap
        runMutation("toggle-favorite", ["toggle-favorite", trackPath])
    }

    function excludeFolder(dirPath) {
        if (!dirPath) return
        selectedGroupKey = ""
        runMutation("exclude-folder", ["exclude-folder", dirPath, effectiveFolder])
    }

    // --- View / Sort / Group navigation (shared & persisted in session + M1 cache) ---
    function setSortMode(mode) {
        const next = MusicLogic.normalizeSortMode(mode) || "custom"
        if (sortMode === next) return
        sortMode = next
        tracksBaseOffset = 0
        tracksActiveLetter = ""
        if (isIndexedPlaylist) loadIndexedTracks(false, false, "")
        scheduleSaveSession(false)
    }

    function cycleSortMode() {
        setSortMode(MusicLogic.cycleSortMode(sortMode))
    }

    function setViewMode(mode) {
        const next = MusicLogic.normalizeViewMode(mode) || "tracks"
        if (viewMode === next) return
        _saveCurrentGroupsCache()
        viewMode = next
        if (next === "tracks") {
            selectedGroupKey = ""
            indexedGroupTracks = []
        } else if (isIndexedPlaylist) {
            if (!_restoreGroupsCache(next)) {
                selectedGroupKey = ""
                indexedGroupTracks = []
                groupsBaseOffset = 0
                groupsActiveLetter = ""
                indexedGroups = []
                groupsModelReset()
                loadIndexedGroups(false, "")
            }
        } else {
            selectedGroupKey = ""
            indexedGroupTracks = []
        }
        scheduleSaveSession(false)
    }

    function cycleViewMode() {
        setViewMode(MusicLogic.cycleViewMode(viewMode))
    }

    function selectGroup(groupKey, groupMeta) {
        selectedGroupKey = groupKey || ""
        selectedGroupMeta = selectedGroupKey ? (groupMeta || findCachedGroupByKey(selectedGroupKey)) : null
        _saveCurrentGroupsCache()
        if (isIndexedPlaylist && selectedGroupKey) loadIndexedGroupTracks(selectedGroupKey)
        else indexedGroupTracks = []
        scheduleSaveSession(false)
    }

    function jumpToTrackGroup(track, mode) {
        if (!track || !track.path) return
        const norm = s => String(s || "").normalize("NFKD").replace(/[\u0300-\u036f]/g, "").trim().toLowerCase().replace(/\s+/g, " ")
        const trackDir = String(track.folderPath || MusicLogic.parentFolderPath(track.path) || "")
        let targetMode = (mode === "folders" || mode === "albums" || mode === "artists")
            ? mode
            : (viewMode === "folders" ? "folders" : (viewMode === "artists" ? "artists" : ((track.album || track.albumKey) ? "albums" : "folders")))

        let key = ""
        if (targetMode === "folders") {
            key = trackDir ? ("dir:" + trackDir.toLowerCase()) : MusicLogic.findGroupKeyForTrack(tracks, track, "folders")
        } else if (targetMode === "artists") {
            const artName = String(track.albumArtist || track.artist || "").trim()
            key = artName ? ("art:" + norm(artName)) : MusicLogic.findGroupKeyForTrack(tracks, track, "artists")
        } else {
            if (track.albumKey) key = String(track.albumKey)
            else if (track.album) key = "alb:" + norm(track.album)
            else key = MusicLogic.findGroupKeyForTrack(tracks, track, "albums")
            if (!key && trackDir) {
                targetMode = "folders"
                key = "dir:" + trackDir.toLowerCase()
            }
        }
        if (!key) return

        _saveCurrentGroupsCache()
        // If current playlist is not indexed and doesn't contain this track, jump in main indexed library
        if (!isIndexedPlaylist && (!Array.isArray(tracks) || !tracks.some(t => t && t.path === track.path))) {
            currentPlaylistId = "__folder__"
        }
        const fallbackTitle = targetMode === "folders"
            ? (MusicLogic.folderBaseName(trackDir) || "Dossier")
            : (targetMode === "artists"
                ? (track.albumArtist || track.artist || "Artiste inconnu")
                : (track.album || MusicLogic.folderBaseName(trackDir) || "Album"))
        const meta = findCachedGroupByKey(key) || {
            key: key,
            mode: targetMode,
            title: fallbackTitle,
            subtitle: track.albumArtist || track.artist || "",
            folderPath: trackDir,
            coverUrl: track.coverUrl || "",
            count: 0,
            totalDuration: 0,
            allLossless: !!track.lossless
        }
        viewMode = targetMode
        selectedGroupKey = key
        selectedGroupMeta = meta
        if (isIndexedPlaylist) {
            if (!_restoreGroupsCache(targetMode)) loadIndexedGroups(false, "")
            selectedGroupKey = key
            selectedGroupMeta = findCachedGroupByKey(key) || meta
            loadIndexedGroupTracks(key)
        }
        scheduleSaveSession(false)
    }

    function jumpToCurrentTrackGroup(mode) {
        if (!currentTrack || !currentTrack.path) return
        jumpToTrackGroup(currentTrack, mode || "")
    }

    // --- Queue ("À suivre") ---
    function enqueueTrackNext(track) {
        if (!track || !track.path) return
        playQueue = MusicLogic.enqueueNext(playQueue, track)
        showFeedback(tr("musicService.playNext", { title: track.title || track.fileName || tr("music.upNext.trackFallback", null, "piste") }, "Jouera juste après : " + (track.title || track.fileName || "piste")))
        scheduleSaveSession(false)
    }

    function enqueueTrackLast(track) {
        if (!track || !track.path) return
        const res = MusicLogic.enqueueLast(playQueue, track)
        playQueue = res.queue
        showFeedback(res.added
            ? tr("musicService.addedToQueue", { count: playQueue.length }, "Ajoutée à la file (" + playQueue.length + ")")
            : tr("musicService.alreadyInQueue", null, "Déjà dans la file « À suivre »"))
        scheduleSaveSession(false)
    }

    function removeQueueAt(idx) {
        playQueue = MusicLogic.removeFromQueue(playQueue, idx)
        scheduleSaveSession(false)
    }

    function moveQueueAt(fromIdx, toIdx) {
        playQueue = MusicLogic.moveQueueItem(playQueue, fromIdx, toIdx)
        scheduleSaveSession(false)
    }

    function clearQueue() {
        if (playQueue.length === 0) return
        playQueue = []
        showFeedback(tr("musicService.queueCleared", null, "File « À suivre » vidée"))
        scheduleSaveSession(false)
    }

    function playGroupTracks(groupTracks, startIndex) {
        if (!Array.isArray(groupTracks) || groupTracks.length === 0) return
        const idx = (typeof startIndex === "number" && startIndex >= 0 && startIndex < groupTracks.length) ? startIndex : 0
        _groupContextTracks = groupTracks.slice()
        _groupContextIndex = idx
        _groupShuffleOrder = shuffle ? MusicLogic.buildShuffleOrder(_groupContextTracks.length, idx) : []
        const first = _groupContextTracks[idx]
        if (first) playQueuedTrack(first, true)
        if (idx === 0 && _groupContextTracks.length > 1) {
            showFeedback(shuffle
                ? tr("musicService.shufflePlayback", { count: _groupContextTracks.length }, "Lecture aléatoire · " + _groupContextTracks.length + " pistes")
                : tr("musicService.playbackStarted", { count: _groupContextTracks.length - 1 }, "Lecture lancée · " + (_groupContextTracks.length - 1) + " piste(s) à suivre"))
        }
        scheduleSaveSession(false)
    }

    function _playGroupContextIndex(gIdx) {
        if (!Array.isArray(_groupContextTracks) || gIdx < 0 || gIdx >= _groupContextTracks.length) return false
        _groupContextIndex = gIdx
        const tr = _groupContextTracks[gIdx]
        if (tr) playQueuedTrack(tr, true)
        return true
    }

    function ensureRandomBuffer(playImmediately) {
        if (!isIndexedPlaylist || !shuffle) return
        if (playImmediately) _pendingRandomPlay = true
        if (!enabled) return
        if (_randomBuffer.length >= 15 && !playImmediately) return
        if (_randomBusy) return
        _randomBusy = true
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const curPath = currentTrack ? (currentTrack.path || "") : ""
        backendClient.call("query-random", _appendFilterFlags([
            plId, "50", activeSearchQuery || "", curPath, effectiveFolder
        ]), null, function(data) {
            svc._randomBusy = false
            svc._applyRandomResult(data)
        })
    }

    function _playNextFromRandomBuffer() {
        if (!Array.isArray(_randomBuffer) || _randomBuffer.length === 0) {
            ensureRandomBuffer(true)
            return
        }
        const cur = currentTrack
        if (cur && cur.path) {
            const hist = Array.isArray(_randomHistory) ? _randomHistory.slice() : []
            if (hist.length === 0 || hist[hist.length - 1].path !== cur.path) {
                hist.push(cur)
                if (hist.length > 100) hist.shift()
                _randomHistory = hist
            }
        }
        const nextTr = _randomBuffer[0]
        _randomBuffer = _randomBuffer.slice(1)
        activeQueuedTrack = null
        activeTrackObj = nextTr
        currentIndex = -1
        playQueuedTrack(nextTr, true)
        if (_randomBuffer.length < 15) ensureRandomBuffer(false)
    }

    function _playPreviousFromRandomHistory() {
        if (!Array.isArray(_randomHistory) || _randomHistory.length === 0) return false
        const cur = currentTrack
        if (cur && cur.path) {
            _randomBuffer = [cur].concat(Array.isArray(_randomBuffer) ? _randomBuffer : [])
        }
        const prevTr = _randomHistory[_randomHistory.length - 1]
        _randomHistory = _randomHistory.slice(0, _randomHistory.length - 1)
        activeQueuedTrack = null
        activeTrackObj = prevTr
        currentIndex = -1
        playQueuedTrack(prevTr, true)
        return true
    }

    function _onShuffleToggled() {
        if (Array.isArray(_groupContextTracks) && _groupContextTracks.length > 0) {
            _groupShuffleOrder = shuffle ? MusicLogic.buildShuffleOrder(_groupContextTracks.length, _groupContextIndex) : []
        }
        if (shuffle) {
            if (isIndexedPlaylist) {
                _randomBuffer = []
                ensureRandomBuffer(false)
            } else {
                rebuildShuffle()
            }
        } else {
            _pendingRandomPlay = false
        }
    }

    function enqueueGroupTracks(groupTracks) {
        if (!Array.isArray(groupTracks) || groupTracks.length === 0) return
        const res = MusicLogic.enqueueManyLast(playQueue, groupTracks)
        playQueue = res.queue
        showFeedback(res.added > 0
            ? tr("musicService.tracksAddedToQueue", { count: res.added }, res.added + " piste(s) ajoutée(s) à la file")
            : tr("musicService.alreadyInQueue", null, "Déjà dans la file « À suivre »"))
        scheduleSaveSession(false)
    }

    // --- Playback & Waveform ---
    function recordTrackPlay(trackPath) {
        if (!trackPath) return
        backendClient.call("record-play", [trackPath], null, null)
    }

    function _cacheWaveformBars(trackPath, bars) {
        if (!trackPath || !Array.isArray(bars) || bars.length === 0) return
        const keys = Object.keys(_waveformCache)
        if (keys.length >= 64) _waveformCache = ({})
        _waveformCache[trackPath] = bars
    }

    function prefetchNextWaveform() {
        if (!enabled || _waveBusy) return
        const info = upNextInfo
        const nextPath = (info && info.track && info.track.path) ? String(info.track.path) : ""
        if (!nextPath || nextPath === waveformForPath || nextPath === _prefetchedWavePath) return
        if (_waveformCache[nextPath]) return
        _prefetchedWavePath = nextPath
        backendClient.call("waveform", [nextPath, "120"], null, function(data) {
            if (data && data.ok && Array.isArray(data.bars) && data.bars.length > 0) {
                svc._cacheWaveformBars(data.path || nextPath, data.bars)
            }
        })
    }

    function startWaveformExtraction(trackPath) {
        if (!trackPath) return
        if (trackPath === waveformForPath && waveformBars.length > 0) {
            prefetchNextWaveform()
            return
        }
        const cached = _waveformCache[trackPath]
        if (Array.isArray(cached) && cached.length > 0) {
            waveformLoading = false
            waveformBars = cached
            waveformForPath = trackPath
            waveformFrameTick()
            prefetchNextWaveform()
            return
        }
        if (_waveBusy) {
            _queuedWavePath = trackPath
            return
        }
        _waveBusy = true
        waveformLoading = true
        const pendingPath = trackPath
        backendClient.callLatest("waveform", "waveform", [trackPath, "120"], null, function(data) {
            svc._waveBusy = false
            svc.waveformLoading = false
            if (data && data.ok && Array.isArray(data.bars) && data.bars.length > 0) {
                const resolvedPath = data.path || pendingPath
                svc._cacheWaveformBars(resolvedPath, data.bars)
                svc.waveformBars = data.bars
                svc.waveformForPath = resolvedPath
                svc.waveformFrameTick()
            }
            if (svc._queuedWavePath && svc._queuedWavePath !== svc.waveformForPath) {
                const next = svc._queuedWavePath
                svc._queuedWavePath = ""
                svc.startWaveformExtraction(next)
            } else {
                svc.prefetchNextWaveform()
            }
        })
    }

    function _applyLoudnessData(trackPath, info) {
        if (!volumeNormEnabled) {
            currentNormGainDb = 0
            currentNormFactor = 1.0
            currentNormSource = "none"
            return
        }
        const res = MusicLogic.computeNormalizationGain(info, true, volumeNormMode, volumeNormTargetLufs)
        currentNormGainDb = res.gainDb
        currentNormFactor = res.factor
        currentNormSource = res.source
    }

    function _cacheLoudness(trackPath, info) {
        if (!trackPath || !info) return
        const keys = Object.keys(_loudnessCache)
        if (keys.length >= 256) _loudnessCache = ({})
        _loudnessCache[trackPath] = info
    }

    function _prefetchNextLoudness() {
        if (!enabled || !volumeNormEnabled) return
        const info = upNextInfo
        const nextPath = (info && info.track && info.track.path) ? String(info.track.path) : ""
        if (!nextPath || nextPath === _loudnessForPath || nextPath === _prefetchedLoudnessPath) return
        if (_loudnessCache[nextPath]) return
        _prefetchedLoudnessPath = nextPath
        backendClient.call("analyze-loudness", [nextPath, "1"], null, function(data) {
            if (data && data.ok) {
                svc._cacheLoudness(data.path || nextPath, data)
            }
        })
    }

    function _refreshCurrentLoudness() {
        if (!volumeNormEnabled) {
            currentNormGainDb = 0
            currentNormFactor = 1.0
            currentNormSource = "none"
            return
        }
        const track = currentTrack
        const trackPath = track && track.path ? String(track.path) : ""
        if (!trackPath) {
            currentNormGainDb = 0
            currentNormFactor = 1.0
            currentNormSource = "none"
            return
        }
        _loudnessForPath = trackPath
        const cached = _loudnessCache[trackPath]
        if (cached) {
            _applyLoudnessData(trackPath, cached)
            _prefetchNextLoudness()
            return
        }
        // Keep unity gain while background analysis runs, then fade smoothly once ready
        currentNormGainDb = 0
        currentNormFactor = 1.0
        currentNormSource = "none"
        const reqPath = trackPath
        backendClient.callLatest("loudness", "analyze-loudness", [trackPath, "1"], null, function(data) {
            if (data && data.ok) {
                const resolved = data.path || reqPath
                svc._cacheLoudness(resolved, data)
                if (svc.currentTrack && svc.currentTrack.path === reqPath) {
                    svc._applyLoudnessData(reqPath, data)
                }
            }
            svc._prefetchNextLoudness()
        })
    }

    function requestWaveformFor(track) {
        if (!track || !track.path) return
        startWaveformExtraction(track.path)
    }

    function rebuildShuffle() {
        if (isIndexedPlaylist) {
            if (shuffle) ensureRandomBuffer(false)
            return
        }
        shuffleOrder = MusicLogic.buildShuffleOrder(tracks.length, currentIndex)
    }

    function playQueuedTrack(track, startImmediately) {
        if (!track || !track.url) {
            statusMessage = track && track.empty
                ? tr("musicService.emptyAudioFile", null, "Fichier audio vide (0 octet).")
                : tr("musicService.fileNotFound", null, "Fichier introuvable.")
            return
        }
        skipBrokenTimer.stop()
        activeQueuedTrack = track
        _restoredPreviewPosMs = 0
        statusMessage = ""
        requestWaveformFor(track)
        if (engine) {
            engine.loadAndPlay(track.url, startImmediately !== false)
            if (startImmediately !== false && track.path) recordTrackPlay(track.path)
        } else {
            statusMessage = tr("musicService.audioEngineNotInit", null, "Moteur audio non initialisé.")
        }
        scheduleSaveSession(true)
        waveformFrameTick()
    }

    function playQueueAtIndex(idx) {
        if (idx < 0 || idx >= playQueue.length) return
        const tr = playQueue[idx]
        playQueue = MusicLogic.removeFromQueue(playQueue, idx)
        playQueuedTrack(tr, true)
    }

    function playIndex(idx, startImmediately) {
        const limitCount = isIndexedPlaylist ? totalTracksCount : tracks.length
        if (idx < 0 || idx >= limitCount) return
        const tr = trackAt(idx)
        if (!tr) {
            if (isIndexedPlaylist) {
                _pendingAutoPlayIndex = idx
                ensureTrackPage(Math.floor(idx / tracksPageSize))
            }
            return
        }
        if (!tr.url) {
            statusMessage = tr.empty
                ? tr("musicService.emptyAudioFile", null, "Fichier audio vide (0 octet).")
                : tr("musicService.fileNotFound", null, "Fichier introuvable.")
            return
        }
        skipBrokenTimer.stop()
        _groupContextTracks = []
        _groupContextIndex = -1
        _groupShuffleOrder = []
        activeQueuedTrack = null
        activeTrackObj = tr
        _restoredPreviewPosMs = 0
        currentIndex = idx
        statusMessage = ""
        if (shuffle && !isIndexedPlaylist && shuffleOrder.length !== tracks.length) rebuildShuffle()
        if (shuffle && isIndexedPlaylist && _randomBuffer.length < 10) ensureRandomBuffer(false)
        requestWaveformFor(tr)
        if (engine) {
            engine.loadAndPlay(tr.url, startImmediately !== false)
            if (startImmediately !== false && tr.path) recordTrackPlay(tr.path)
        } else {
            statusMessage = tr("musicService.audioEngineNotInit", null, "Moteur audio non initialisé.")
        }
        scheduleSaveSession(true)
        waveformFrameTick()
        trackFocusRequested()
    }

    function togglePlayPause() {
        if (!engine) {
            statusMessage = tr("musicService.audioEngineNotInit", null, "Moteur audio non initialisé.")
            return
        }
        if (engine.playing) {
            engine.pause()
        } else if (engine.sourceUrl) {
            engine.play()
        } else if ((isIndexedPlaylist ? totalTracksCount : tracks.length) > 0) {
            playIndex(currentIndex >= 0 ? currentIndex : 0, true)
        }
    }

    function playNext(autoEnd) {
        if (autoEnd && repeatMode === "one" && engine && (activeQueuedTrack || activeTrackObj || currentIndex >= 0)) {
            engine.seek(0)
            engine.play()
            return
        }
        // 1. User-queued manual tracks ("À suivre") always take priority
        if (Array.isArray(playQueue) && playQueue.length > 0) {
            const shifted = MusicLogic.shiftQueue(playQueue)
            playQueue = shifted.queue
            if (shifted.track) {
                playQueuedTrack(shifted.track, true)
                return
            }
        }
        // 2. Active Album / Folder playback context (respects shuffle toggle live!)
        if (Array.isArray(_groupContextTracks) && _groupContextTracks.length > 0) {
            if (shuffle && _groupShuffleOrder.length !== _groupContextTracks.length)
                _groupShuffleOrder = MusicLogic.buildShuffleOrder(_groupContextTracks.length, _groupContextIndex)
            const gNext = MusicLogic.nextTrackIndex(_groupContextIndex, _groupContextTracks.length, repeatMode, shuffle, _groupShuffleOrder, !!autoEnd)
            if (gNext >= 0) {
                _playGroupContextIndex(gNext)
                return
            }
            if (engine) {
                activeQueuedTrack = null
                activeTrackObj = null
                engine.stop()
            }
            return
        }
        // 3. Indexed SQLite library (50K+ tracks) in shuffle mode -> true random buffer across whole library
        if (isIndexedPlaylist && shuffle) {
            if (totalTracksCount === 0) {
                if (engine) engine.stop()
                return
            }
            _playNextFromRandomBuffer()
            return
        }
        // 4. Sequential indexed library or in-memory playlist (with shuffleOrder for non-indexed playlists)
        const totalCnt = isIndexedPlaylist ? totalTracksCount : tracks.length
        if (totalCnt === 0) {
            if (engine) engine.stop()
            return
        }
        if (shuffle && !isIndexedPlaylist && shuffleOrder.length !== totalCnt) rebuildShuffle()
        const nextIdx = MusicLogic.nextTrackIndex(currentIndex, totalCnt, repeatMode, shuffle, shuffleOrder, !!autoEnd)
        if (nextIdx >= 0) {
            playIndex(nextIdx, true)
        } else if (engine) {
            activeQueuedTrack = null
            activeTrackObj = null
            engine.stop()
        }
    }

    function playPrevious() {
        if (positionMs > 3000 && engine && (activeQueuedTrack || activeTrackObj || currentIndex >= 0)) {
            engine.seek(0)
            if (!engine.playing) engine.play()
            return
        }
        if (Array.isArray(_groupContextTracks) && _groupContextTracks.length > 0) {
            if (shuffle && _groupShuffleOrder.length !== _groupContextTracks.length)
                _groupShuffleOrder = MusicLogic.buildShuffleOrder(_groupContextTracks.length, _groupContextIndex)
            const gAct = MusicLogic.previousTrackAction(_groupContextIndex, positionMs, _groupContextTracks.length, repeatMode, shuffle, _groupShuffleOrder)
            if (gAct.restart && engine) {
                engine.seek(0)
                if (!engine.playing) engine.play()
            } else if (gAct.index >= 0) {
                _playGroupContextIndex(gAct.index)
            }
            return
        }
        if (isIndexedPlaylist && shuffle) {
            if (_playPreviousFromRandomHistory()) return
            if (engine) { engine.seek(0); if (!engine.playing) engine.play() }
            return
        }
        const totalCnt = isIndexedPlaylist ? totalTracksCount : tracks.length
        if (totalCnt === 0) return
        if (shuffle && !isIndexedPlaylist && shuffleOrder.length !== totalCnt) rebuildShuffle()
        const act = MusicLogic.previousTrackAction(currentIndex, positionMs, totalCnt, repeatMode, shuffle, shuffleOrder)
        if (act.restart && engine) {
            engine.seek(0)
            if (!engine.playing) engine.play()
        } else if (act.index >= 0) {
            playIndex(act.index, true)
        }
    }

    function seek(ms) {
        _restoredPreviewPosMs = Math.max(0, Math.round(ms))
        if (engine) engine.seek(ms)
        scheduleSaveSession(false)
        waveformFrameTick()
    }

    function setVolume(lvl) {
        const clamped = Math.max(0, Math.min(1, lvl))
        volumeLevel = clamped
        if (muted && clamped > 0) muted = false
        if (engine) {
            engine.volume = clamped
            engine.userMuted = muted
        }
        scheduleSaveSession(false)
    }

    function setDockPosition(nx, ny) {
        dockPosX = (typeof nx === "number" && Number.isFinite(nx) && nx >= 0) ? Math.round(Math.max(0, Math.min(1, nx)) * 1000) / 1000 : -1
        dockPosY = (typeof ny === "number" && Number.isFinite(ny) && ny >= 0) ? Math.round(Math.max(0, Math.min(1, ny)) * 1000) / 1000 : -1
        scheduleSaveSession(false)
    }

    function toggleMute() {
        muted = !muted
        if (engine) engine.userMuted = muted
        scheduleSaveSession(false)
    }

    function toggleShuffle() {
        shuffle = !shuffle
        _onShuffleToggled()
        scheduleSaveSession(false)
    }

    function cycleRepeatMode() {
        repeatMode = MusicLogic.cycleRepeat(repeatMode)
        scheduleSaveSession(false)
    }

    // --- Lyrics & Karaoke API (Lots 1 + 2 + 3) ---
    function _applyLyricsResponse(data, trackPath) {
        lyricsLoading = false
        if (!data || !data.ok) return
        if (currentTrack && currentTrack.path && trackPath && currentTrack.path !== trackPath) return
        lyricsTrackPath = trackPath || ""
        lyricsSource = String(data.source || "none")
        lyricsSyncedRaw = String(data.syncedLrc || "")
        lyricsPlainRaw = String(data.plainText || "")
        lyricsOffsetMs = Number.isFinite(Number(data.offsetMs)) ? Math.round(Number(data.offsetMs)) : 0
        lyricsParsed = LyricsParser.parseLyrics(lyricsSyncedRaw, lyricsPlainRaw)
    }

    function setLyricsMode(mode) {
        const clean = (mode === "panel" || mode === "karaoke") ? mode : "off"
        if (lyricsMode === clean) return
        lyricsMode = clean
        if (clean !== "off" && currentTrack && currentTrack.path && lyricsTrackPath !== currentTrack.path) {
            loadLyricsForCurrentTrack(false)
        }
    }

    function cycleLyricsMode() {
        const next = lyricsMode === "off" ? "karaoke" : (lyricsMode === "karaoke" ? "panel" : "off")
        setLyricsMode(next)
    }

    function loadLyricsForCurrentTrack(forceOnline) {
        const trk = currentTrack
        if (!trk || !trk.path) {
            lyricsTrackPath = ""
            lyricsSource = "none"
            lyricsSyncedRaw = ""
            lyricsPlainRaw = ""
            lyricsOffsetMs = 0
            lyricsParsed = LyricsParser.parseLyrics("", "")
            lyricsLoading = false
            return
        }
        const path = String(trk.path)
        lyricsLoading = true
        const payload = {
            path: path,
            artist: String(trk.artist || ""),
            title: String(trk.title || ""),
            album: String(trk.album || ""),
            durationSec: trk.duration > 0 ? Math.round(trk.duration) : Math.round(durationMs / 1000),
            allowOnline: !!lyricsOnlineEnabled,
            forceOnline: !!forceOnline,
            saveSidecarLrc: !!lyricsSaveSidecarLrc
        }
        backendClient.callLatest("lyrics", "get-lyrics", [], payload, function(data) {
            svc._applyLyricsResponse(data, path)
            if (forceOnline) {
                if (data && data.ok && (data.syncedLrc || data.plainText)) {
                    svc.showFeedback(svc.tr("music.lyrics.fetchedOnline", null, "Paroles trouvées sur LRCLIB"))
                } else {
                    svc.showFeedback(svc.tr("music.lyrics.notFoundOnline", null, "Aucune parole trouvée sur LRCLIB"))
                }
            }
        })
    }

    function fetchAlbumLyrics() {
        const trk = currentTrack
        if (!trk || !trk.path || lyricsAlbumFetching) return
        const targetAlbum = String(trk.album || "").trim().toLowerCase()
        const targetArtist = String(trk.albumArtist || trk.artist || "").trim().toLowerCase()
        const pool = []
        const seen = {}
        function addCandidate(t) {
            if (!t || !t.path) return
            const p = String(t.path)
            if (seen[p]) return
            const al = String(t.album || "").trim().toLowerCase()
            const ar = String(t.albumArtist || t.artist || "").trim().toLowerCase()
            if (targetAlbum && al !== targetAlbum) return
            if (!targetAlbum && p !== String(trk.path)) return
            if (targetArtist && ar && ar !== targetArtist && al !== targetAlbum) return
            seen[p] = true
            pool.push({
                path: p,
                artist: String(t.artist || ""),
                title: String(t.title || ""),
                album: String(t.album || ""),
                durationSec: t.duration > 0 ? Math.round(t.duration) : 0
            })
        }
        addCandidate(trk)
        const sources = [queue, tracks]
        for (let s = 0; s < sources.length; ++s) {
            const arr = sources[s]
            if (!Array.isArray(arr)) continue
            for (let i = 0; i < arr.length; ++i) addCandidate(arr[i])
        }
        if (pool.length === 0) return
        lyricsAlbumFetching = true
        showFeedback(tr("music.lyrics.albumFetching", { count: pool.length }, "Téléchargement des paroles de l'album…"))
        backendClient.callLatest("lyrics-album", "fetch-album-lyrics", [], { tracks: pool, saveSidecarLrc: !!lyricsSaveSidecarLrc }, function(data) {
            svc.lyricsAlbumFetching = false
            if (data && data.ok) {
                const found = Number(data.synced || 0) + Number(data.plain || 0) + Number(data.cached || 0)
                const total = Number(data.total || pool.length)
                svc.showFeedback(svc.tr("music.lyrics.albumFetched", { found: found, total: total }, "Paroles sauvegardées : " + found + "/" + total))
                svc.lyricsTrackPath = ""
                svc.loadLyricsForCurrentTrack(false)
            } else {
                svc.showFeedback(svc.tr("music.lyrics.albumFetchError", null, "Impossible de télécharger les paroles de l'album"))
            }
        })
    }

    function adjustLyricsOffset(deltaMs) {
        const trk = currentTrack
        if (!trk || !trk.path) return
        const next = Math.max(-30000, Math.min(30000, lyricsOffsetMs + Math.round(deltaMs)))
        lyricsOffsetMs = next
        backendClient.callLatest("lyrics-offset", "set-lyrics-offset", [], { path: String(trk.path), offsetMs: next }, function() {})
    }

    function resetLyricsOffset() {
        const trk = currentTrack
        if (!trk || !trk.path) return
        lyricsOffsetMs = 0
        backendClient.callLatest("lyrics-offset", "set-lyrics-offset", [], { path: String(trk.path), offsetMs: 0 }, function() {})
    }

    function saveManualLyrics(text) {
        const trk = currentTrack
        if (!trk || !trk.path) return
        const path = String(trk.path)
        backendClient.callLatest("lyrics-set", "set-lyrics", [], { path: path, text: String(text || ""), offsetMs: lyricsOffsetMs, saveSidecarLrc: !!lyricsSaveSidecarLrc }, function(data) {
            svc._applyLyricsResponse(data, path)
            if (data && data.ok) svc.showFeedback(svc.tr("music.lyrics.saved", null, "Paroles enregistrées"))
        })
    }

    function importLyricsFile(filePath) {
        const trk = currentTrack
        if (!trk || !trk.path || !filePath) return
        const path = String(trk.path)
        backendClient.callLatest("lyrics-import", "import-lyrics-file", [], { path: path, filePath: String(filePath), saveSidecarLrc: !!lyricsSaveSidecarLrc }, function(data) {
            svc._applyLyricsResponse(data, path)
            if (data && data.ok) svc.showFeedback(svc.tr("music.lyrics.imported", null, "Fichier de paroles importé"))
            else svc.showFeedback(svc.tr("music.lyrics.importError", null, "Impossible de lire ce fichier de paroles"))
        })
    }

    function clearLyricsForCurrentTrack() {
        const trk = currentTrack
        if (!trk || !trk.path) return
        const path = String(trk.path)
        backendClient.callLatest("lyrics-clear", "clear-lyrics", [], { path: path }, function() {
            svc.lyricsTrackPath = ""
            svc.loadLyricsForCurrentTrack(false)
            svc.showFeedback(svc.tr("music.lyrics.cleared", null, "Cache paroles réinitialisé"))
        })
    }

    function refreshVocalCutCapabilities() {
        backendClient.callLatest("vocal-cut-cap", "vocal-cut-capabilities", [], {}, function(data) {
            if (!data || !data.ok) return
            svc.vocalCutFfmpegAvailable = !!data.ffmpeg
            svc.vocalCutDemucsAvailable = !!data.demucs
            svc.vocalCutCachedFiles = Number(data.cachedFiles || 0)
        })
    }

    function clearKaraokeCache() {
        backendClient.callLatest("vocal-cut-clear", "clear-karaoke-cache", [], {}, function(data) {
            svc.vocalCutCachedFiles = 0
            if (data && data.ok) {
                svc.showFeedback(svc.tr("music.karaoke.cacheCleared", { count: data.removed || 0 }, "Cache karaoké vidé"))
            }
        })
    }

    function toggleVocalCut() {
        const trk = currentTrack
        if (!trk || !trk.path || !trk.url) return
        if (vocalCutEnabled) {
            vocalCutEnabled = false
            vocalCutPreparing = false
            if (engine) {
                const pos = positionMs
                const playing = isPlaying
                engine.loadAtPosition(trk.url, pos, playing)
            }
            showFeedback(tr("music.karaoke.vocalRestored", null, "Piste originale rétablie"))
            return
        }
        const path = String(trk.path)
        if (vocalCutTrackPath === path && vocalCutAudioUrl.length > 0 && vocalCutActiveEngine === karaokeAudioEngine) {
            vocalCutEnabled = true
            if (engine) engine.loadAtPosition(vocalCutAudioUrl, positionMs, isPlaying)
            showFeedback(tr("music.karaoke.vocalCutOn", null, "Mode Karaoké audio activé"))
            return
        }
        vocalCutPreparing = true
        showFeedback(tr("music.karaoke.preparing", null, "Préparation de la piste karaoké…"))
        const wantedEngine = karaokeAudioEngine
        backendClient.callLatest("vocal-cut", "prepare-vocal-cut", [], { path: path, engine: wantedEngine }, function(data) {
            svc.vocalCutPreparing = false
            if (!svc.currentTrack || svc.currentTrack.path !== path) return
            if (data && data.ok && data.audioUrl) {
                svc.vocalCutTrackPath = path
                svc.vocalCutAudioUrl = String(data.audioUrl)
                svc.vocalCutActiveEngine = String(data.engine || wantedEngine)
                svc.vocalCutEnabled = true
                if (svc.engine) svc.engine.loadAtPosition(svc.vocalCutAudioUrl, svc.positionMs, svc.isPlaying)
                svc.refreshVocalCutCapabilities()
                svc.showFeedback(svc.tr("music.karaoke.vocalCutOn", null, "Mode Karaoké audio activé"))
            } else {
                svc.vocalCutEnabled = false
                const err = data && data.error === "ffmpeg-missing"
                    ? svc.tr("music.karaoke.ffmpegMissing", null, "ffmpeg requis pour la réduction vocale")
                    : svc.tr("music.karaoke.prepareFailed", null, "Impossible de préparer la piste karaoké")
                svc.showFeedback(err)
            }
        })
    }

    function _onCurrentTrackLyricsSync() {
        if (vocalCutEnabled) {
            vocalCutEnabled = false
            vocalCutPreparing = false
        }
        const p = currentTrack && currentTrack.path ? String(currentTrack.path) : ""
        if (p !== lyricsTrackPath) {
            lyricsTrackPath = ""
            lyricsSource = ""
            lyricsSyncedRaw = ""
            lyricsPlainRaw = ""
            lyricsOffsetMs = 0
            lyricsParsed = LyricsParser.parseLyrics("", "")
            if (lyricsMode !== "off" && p) {
                loadLyricsForCurrentTrack(false)
            }
        }
    }

    Component.onCompleted: {
        if (enabled) {
            refreshLibrary()
            refreshVocalCutCapabilities()
        }
    }
    Component.onDestruction: {
        flushSessionState()
    }
}

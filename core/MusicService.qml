import QtQuick
import Quickshell
import Quickshell.Io
import "../widgets/MusicPlayer.js" as MusicLogic

// Single shared music player service per EdgeDeck profile.
// Guarantees one audio engine, one PipeWire stream, synchronized playback & playlists
// across all MusicPlayerWidget instances, and full session resume on startup.
Item {
    id: svc
    visible: false

    property var audioRouting: null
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
    property bool enabled: false
    property string activeWidgetId: ""
    property string fallbackFolderPath: ""
    property string defaultMusicDir: ""
    property bool resumeSession: true
    property bool continueOffPage: true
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
    property string activeSearchQuery: ""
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
    property string _pendingResumeTrackPath: ""
    property var _pendingResumeTrackObj: null
    property real _pendingResumePositionMs: 0
    property real _restoredPreviewPosMs: 0
    property int _ignoreNextLibraryRevision: 0
    property string lastTargetPlaylistId: ""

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

    // Backend process: list playlists + profile libraryConfig + session state
    Process {
        id: listProc
        property string buffer: ""
        property bool handled: false
        property bool pendingRefresh: false
        stdout: SplitParser {
            onRead: line => {
                listProc.buffer += line + "\n"
                listProc.tryConsume(line)
            }
        }
        onRunningChanged: if (running) { buffer = ""; handled = false }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            if (data.ok && Array.isArray(data.playlists)) {
                svc.playlists = data.playlists
                if (Array.isArray(data.favoritesPaths))
                    svc.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
                let sessionPlId = ""
                const hasSavedSession = !!(data.session && typeof data.session === "object" && Number(data.session.updatedAt || 0) > 0)
                if (!svc._sessionRestored && svc.resumeSession && hasSavedSession) {
                    svc._sessionRestored = true
                    const st = MusicLogic.normalizeSessionState(data.session)
                    if (st.playlistId) sessionPlId = st.playlistId
                    if (st.trackPath) {
                        svc._pendingResumeTrackPath = st.trackPath
                        svc._pendingResumeTrackObj = (data.session.track && typeof data.session.track === "object") ? data.session.track : null
                        svc._pendingResumePositionMs = st.positionMs
                    }
                    svc.viewMode = st.viewMode || "tracks"
                    svc.selectedGroupKey = st.selectedGroupKey || ""
                    svc.sortMode = st.sortMode || "custom"
                    if (Array.isArray(st.queueTracks) && st.queueTracks.length > 0)
                        svc.playQueue = st.queueTracks
                    svc.shuffle = st.shuffle
                    svc.repeatMode = st.repeatMode
                    svc.muted = st.muted
                    svc.volumeLevel = Math.max(0, Math.min(1, st.volume / 100.0))
                    if (svc.engine) {
                        svc.engine.volume = svc.volumeLevel
                        svc.engine.userMuted = svc.muted
                    }
                } else if (!svc._sessionRestored) {
                    svc._sessionRestored = true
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
            } else {
                svc.statusMessage = svc.tr("musicService.libraryReadError", null, "Impossible de lire la bibliothèque.")
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (!listProc.handled) {
                try {
                    const data = JSON.parse(listProc.buffer.trim() || "{}")
                    listProc.handled = true
                    listProc.applyResult(data)
                } catch (e) {
                    svc.statusMessage = svc.tr("musicService.audioLibraryError", null, "Erreur bibliothèque audio.")
                }
            }
            if (listProc.pendingRefresh) {
                listProc.pendingRefresh = false
                svc.refreshLibrary()
            }
        })
    }

    // Backend process: load playlist tracks
    Process {
        id: loadProc
        property string buffer: ""
        property bool handled: false
        property bool autoPlayFirst: false
        stdout: SplitParser {
            onRead: line => {
                loadProc.buffer += line + "\n"
                loadProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.loadingTracksView = running
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            if (data.ok && Array.isArray(data.tracks)) {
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

                const kept = prevPath ? data.tracks.findIndex(t => t.path === prevPath) : -1
                if (kept >= 0) {
                    svc.currentIndex = kept
                    svc.trackFocusRequested()
                } else if (data.tracks.length > 0) {
                    svc.currentIndex = 0
                    if (loadProc.autoPlayFirst) svc.playIndex(0, true)
                    else svc.requestWaveformFor(data.tracks[0])
                } else {
                    svc.currentIndex = -1
                }
                if (svc.shuffle) svc.rebuildShuffle()
            }
        }
        onExited: (code) => Qt.callLater(() => {
            svc.loadingTracksView = false
            if (loadProc.handled) return
            try {
                const data = JSON.parse(loadProc.buffer.trim() || "{}")
                loadProc.handled = true
                loadProc.applyResult(data)
            } catch (e) {
                svc.statusMessage = svc.tr("musicService.playlistLoadError", null, "Erreur chargement playlist.")
            }
        })
    }

    // Backend process: background incremental SQLite index scan with streaming --progress (supports 50K+ tracks + Stop)
    Process {
        id: scanIndexProc
        property string buffer: ""
        property bool handled: false
        property bool cancelled: false
        stdout: SplitParser {
            onRead: line => {
                scanIndexProc.buffer += line + "\n"
                scanIndexProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.indexing = running
            if (running) {
                buffer = ""
                handled = false
                cancelled = false
                svc.indexPhase = "discovering"
                svc.indexDiscovered = 0
                svc.indexProcessed = 0
                svc.indexTotal = 0
                svc.indexPercent = -1
                svc.indexCurrentFolder = ""
            }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (!data || typeof data !== "object") return
                if (data.event === "progress") {
                    svc.indexPhase = data.phase || "indexing"
                    svc.indexDiscovered = Number(data.discovered) || 0
                    svc.indexProcessed = Number(data.processed) || 0
                    svc.indexTotal = Number(data.total) || 0
                    svc.indexPercent = (typeof data.percent === "number") ? Math.round(data.percent) : -1
                    svc.indexCurrentFolder = data.currentFolder || ""
                    return
                }
                if ("ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function resetProgress() {
            svc.indexing = false
            svc.indexPhase = ""
            svc.indexPercent = -1
            svc.indexCurrentFolder = ""
        }
        function applyResult(data) {
            resetProgress()
            if (scanIndexProc.cancelled) return
            if (data.ok) {
                if ((data.added || 0) > 0 || (data.updated || 0) > 0 || (data.removed || 0) > 0) {
                    svc.showFeedback(svc.tr("musicService.libraryIndexed", { total: data.total || 0 }, "Bibliothèque indexée : " + (data.total || 0) + " pistes"))
                }
                svc.refreshLibrary()
                svc.notifySharedLibraryChanged()
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (scanIndexProc.cancelled) {
                scanIndexProc.cancelled = false
                scanIndexProc.resetProgress()
                return
            }
            if (scanIndexProc.handled) return
            const lines = scanIndexProc.buffer.trim().split("\n")
            for (let i = lines.length - 1; i >= 0; i--) {
                const l = lines[i].trim()
                if (!l.startsWith("{")) continue
                try {
                    const data = JSON.parse(l)
                    if (data && typeof data === "object" && "ok" in data) {
                        scanIndexProc.handled = true
                        scanIndexProc.applyResult(data)
                        return
                    }
                } catch (e) {}
            }
            scanIndexProc.resetProgress()
        })
    }

    // Backend process: opt-in background online enrichment (1 request per album, streaming --progress + Stop)
    Process {
        id: enrichProc
        property string buffer: ""
        property bool handled: false
        property bool cancelled: false
        stdout: SplitParser {
            onRead: line => {
                enrichProc.buffer += line + "\n"
                enrichProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.enriching = running
            if (running) {
                buffer = ""
                handled = false
                cancelled = false
                svc.enrichProcessed = 0
                svc.enrichTotal = 0
                svc.enrichPercent = -1
                svc.enrichCoversAdded = 0
                svc.enrichCurrentItem = ""
            }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (!data || typeof data !== "object") return
                if (data.event === "progress") {
                    svc.enrichProcessed = Number(data.processed) || 0
                    svc.enrichTotal = Number(data.total) || 0
                    svc.enrichPercent = (typeof data.percent === "number") ? Math.round(data.percent) : -1
                    svc.enrichCoversAdded = Number(data.coversAdded) || 0
                    svc.enrichCurrentItem = data.currentItem || ""
                    return
                }
                if ("ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function resetProgress() {
            svc.enriching = false
            svc.enrichPercent = -1
            svc.enrichCurrentItem = ""
        }
        function applyResult(data) {
            resetProgress()
            if (enrichProc.cancelled) return
            if (data.ok) {
                const alb = Number(data.enrichedAlbums) || 0
                const cov = Number(data.coversAdded) || 0
                if (alb > 0)
                    svc.showFeedback(cov > 0
                        ? svc.tr("musicService.enrichedAlbumsCovers", { albums: alb, covers: cov }, "Enrichi : " + alb + " album(s) · " + cov + " jaquette(s)")
                        : svc.tr("musicService.enrichedAlbums", { albums: alb }, "Enrichi : " + alb + " album(s)"))
                else if ((Number(data.total) || 0) === 0)
                    svc.showFeedback(svc.tr("musicService.alreadyEnriched", null, "Bibliothèque déjà enrichie."))
                else
                    svc.showFeedback(svc.tr("musicService.noNewOnlineInfo", null, "Aucune nouvelle info trouvée en ligne."))
                svc.refreshLibrary()
                svc.notifySharedLibraryChanged()
            } else if (data.error === "enrichment-disabled") {
                svc.showFeedback(svc.tr("musicService.enrichmentDisabled", null, "Enrichissement en ligne désactivé (activer dans Studio)."))
            } else if (data.error) {
                svc.showFeedback(svc.tr("musicService.enrichmentError", { error: data.error }, "Enrichissement : " + data.error))
            }
            svc.enrichFinished()
        }
        onExited: (code) => Qt.callLater(() => {
            if (enrichProc.cancelled) {
                enrichProc.cancelled = false
                enrichProc.resetProgress()
                svc.enrichFinished()
                return
            }
            if (enrichProc.handled) return
            const lines = enrichProc.buffer.trim().split("\n")
            for (let i = lines.length - 1; i >= 0; i--) {
                const l = lines[i].trim()
                if (!l.startsWith("{")) continue
                try {
                    const data = JSON.parse(l)
                    if (data && typeof data === "object" && "ok" in data) {
                        enrichProc.handled = true
                        enrichProc.applyResult(data)
                        return
                    }
                } catch (e) {}
            }
            enrichProc.resetProgress()
            svc.enrichFinished()
        })
    }

    // Backend process: on-demand single-track enrichment or AcoustID fingerprint lookup
    Process {
        id: enrichTrackProc
        property string buffer: ""
        property bool handled: false
        property bool usedFingerprint: false
        stdout: SplitParser {
            onRead: line => {
                enrichTrackProc.buffer += line + "\n"
                enrichTrackProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.enrichingSingleTrack = running
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            svc.enrichingSingleTrack = false
            if (data.ok) {
                if (data.matched) {
                    const src = data.source ? (" (" + data.source + ")") : ""
                    const label = [data.artist || "", data.title || ""].filter(Boolean).join(" — ")
                    svc.showFeedback(svc.tr("musicService.trackEnriched", { source: src, detail: label ? (" : " + label) : "" }, "Piste enrichie" + src + (label ? (" : " + label) : "")))
                    svc.refreshLibrary()
                    svc.notifySharedLibraryChanged()
                } else {
                    svc.showFeedback(enrichTrackProc.usedFingerprint
                        ? svc.tr("musicService.fingerprintUnmatched", null, "Empreinte non reconnue sur AcoustID.")
                        : svc.tr("musicService.noOnlineMatch", null, "Aucune correspondance en ligne."))
                }
            } else if (data.error === "missing-acoustid-key") {
                svc.showFeedback(svc.tr("musicService.missingAcoustidKey", null, "Clé API AcoustID requise (Studio → Enrichissement en ligne)."))
            } else if (data.error === "fpcalc-unavailable") {
                svc.showFeedback(svc.tr("musicService.fpcalcUnavailable", null, "Outil fpcalc absent (installer chromaprint)."))
            } else if (data.error) {
                svc.showFeedback(svc.tr("musicService.enrichmentFailed", { error: data.error }, "Enrichissement impossible : " + data.error))
            }
            svc.enrichFinished()
        }
        onExited: (code) => Qt.callLater(() => {
            svc.enrichingSingleTrack = false
            if (enrichTrackProc.handled) return
            try {
                const data = JSON.parse(enrichTrackProc.buffer.trim() || "{}")
                enrichTrackProc.handled = true
                enrichTrackProc.applyResult(data)
            } catch (e) {
                svc.showFeedback(svc.tr("musicService.trackEnrichError", null, "Erreur enrichissement piste."))
            }
        })
    }

    // Backend process: sparse paginated SQLite track query (300 tracks per page, bidirectional)
    Process {
        id: queryTracksProc
        property string buffer: ""
        property bool handled: false
        property bool appendMode: false
        property bool jumpMode: false
        property int requestedPage: 0
        property bool autoPlayFirst: false
        stdout: SplitParser {
            onRead: line => {
                queryTracksProc.buffer += line + "\n"
                queryTracksProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.loadingMoreTracks = running && appendMode
            svc.loadingTracksView = running && !appendMode
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            svc.loadingMoreTracks = false
            svc.loadingTracksView = false
            if (!data.ok || !Array.isArray(data.tracks)) return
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

            if (queryTracksProc.appendMode) {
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

            if (queryTracksProc.jumpMode) {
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
                if (queryTracksProc.autoPlayFirst) svc.playIndex(0, true)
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
        onExited: (code) => Qt.callLater(() => {
            svc.loadingMoreTracks = false
            svc.loadingTracksView = false
            if (!queryTracksProc.handled) {
                try {
                    const data = JSON.parse(queryTracksProc.buffer.trim() || "{}")
                    queryTracksProc.handled = true
                    queryTracksProc.applyResult(data)
                } catch (e) {}
            }
            if (svc._wantedTrackPage >= 0 && !svc._tracksPages[svc._wantedTrackPage]) {
                const nextP = svc._wantedTrackPage
                svc._wantedTrackPage = -1
                svc._fetchTracksPageNow(nextP)
            }
        })
    }

    Timer {
        id: trackPageFetchTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (svc._wantedTrackPage >= 0 && !queryTracksProc.running) {
                const p = svc._wantedTrackPage
                svc._wantedTrackPage = -1
                if (!svc._tracksPages[p]) svc._fetchTracksPageNow(p)
            }
        }
    }

    // Backend process: sparse SQLite aggregated Albums / Folders grid query (bidirectional)
    Process {
        id: queryGroupsProc
        property string buffer: ""
        property bool handled: false
        property bool appendMode: false
        property bool jumpMode: false
        property int requestedPage: 0
        stdout: SplitParser {
            onRead: line => {
                queryGroupsProc.buffer += line + "\n"
                queryGroupsProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.loadingMoreGroups = running && appendMode
            svc.loadingGroupsView = running && !appendMode
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            svc.loadingMoreGroups = false
            svc.loadingGroupsView = false
            if (!data.ok || !Array.isArray(data.groups)) return
            svc.totalGroupsCount = Number(data.totalCount) || 0
            svc.hasMoreGroups = !!data.hasMore
            const pageOff = Number(data.offset) || 0
            const pageIdx = Math.floor(pageOff / svc.groupsPageSize)

            if (queryGroupsProc.appendMode) {
                svc._storeGroupsPage(pageIdx, data.groups)
            } else if (queryGroupsProc.jumpMode) {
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
        onExited: (code) => Qt.callLater(() => {
            svc.loadingMoreGroups = false
            svc.loadingGroupsView = false
            if (!queryGroupsProc.handled) {
                try {
                    const data = JSON.parse(queryGroupsProc.buffer.trim() || "{}")
                    queryGroupsProc.handled = true
                    queryGroupsProc.applyResult(data)
                } catch (e) {}
            }
            if (svc._wantedGroupPage >= 0 && !svc._groupsPages[svc._wantedGroupPage]) {
                const nextP = svc._wantedGroupPage
                svc._wantedGroupPage = -1
                svc._fetchGroupsPageNow(nextP)
            }
        })
    }

    Timer {
        id: groupPageFetchTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (svc._wantedGroupPage >= 0 && !queryGroupsProc.running) {
                const p = svc._wantedGroupPage
                svc._wantedGroupPage = -1
                if (!svc._groupsPages[p]) svc._fetchGroupsPageNow(p)
            }
        }
    }

    // Backend process: SQLite tracks inside an opened Album / Folder card
    Process {
        id: queryGroupTracksProc
        property string buffer: ""
        property bool handled: false
        property bool autoPlayOnLoad: false
        stdout: SplitParser {
            onRead: line => {
                queryGroupTracksProc.buffer += line + "\n"
                queryGroupTracksProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.loadingGroupDetail = running
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            svc.loadingGroupDetail = false
            if (!data.ok || !Array.isArray(data.tracks)) return
            svc.indexedGroupTracks = data.tracks
            if (svc.selectedGroupMeta && svc.selectedGroupMeta.key === data.groupKey) {
                let cov = svc.selectedGroupMeta.coverUrl || ""
                if (!cov) {
                    for (let i = 0; i < data.tracks.length; i++) {
                        if (data.tracks[i] && data.tracks[i].coverUrl) { cov = data.tracks[i].coverUrl; break }
                    }
                }
                svc.selectedGroupMeta = Object.assign({}, svc.selectedGroupMeta, {
                    count: Number(data.count) || data.tracks.length,
                    totalDuration: Number(data.totalDuration) || 0,
                    coverUrl: cov
                })
            }
            svc._saveCurrentGroupsCache()
            const shouldPlay = queryGroupTracksProc.autoPlayOnLoad
            queryGroupTracksProc.autoPlayOnLoad = false
            if (shouldPlay && data.tracks.length > 0) svc.playGroupTracks(data.tracks, 0)
            svc.trackFocusRequested()
        }
        onExited: (code) => Qt.callLater(() => {
            svc.loadingGroupDetail = false
            if (queryGroupTracksProc.handled) return
            try {
                const data = JSON.parse(queryGroupTracksProc.buffer.trim() || "{}")
                queryGroupTracksProc.handled = true
                queryGroupTracksProc.applyResult(data)
            } catch (e) {}
        })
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

    // Backend process: true random batch across the entire SQLite library (50K+ safe)
    Process {
        id: randomProc
        property string buffer: ""
        property bool handled: false
        stdout: SplitParser {
            onRead: line => {
                randomProc.buffer += line + "\n"
                randomProc.tryConsume(line)
            }
        }
        onRunningChanged: if (running) { buffer = ""; handled = false }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            if (!data.ok || !Array.isArray(data.tracks)) {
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
        onExited: (code) => Qt.callLater(() => {
            if (randomProc.handled) return
            try {
                const data = JSON.parse(randomProc.buffer.trim() || "{}")
                randomProc.handled = true
                randomProc.applyResult(data)
            } catch (e) {
                svc._pendingRandomPlay = false
            }
        })
    }

    // Backend process: waveform extraction
    Process {
        id: waveProc
        property string buffer: ""
        property string pendingPath: ""
        stdout: SplitParser { onRead: line => waveProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            svc.waveformLoading = false
            try {
                const data = JSON.parse(waveProc.buffer.trim() || "{}")
                if (data.ok && Array.isArray(data.bars) && data.bars.length > 0) {
                    svc.waveformBars = data.bars
                    svc.waveformForPath = data.path || waveProc.pendingPath
                    svc.waveformFrameTick()
                }
            } catch (e) {}
            if (svc._queuedWavePath && svc._queuedWavePath !== svc.waveformForPath) {
                const next = svc._queuedWavePath
                svc._queuedWavePath = ""
                svc.startWaveformExtraction(next)
            }
        }
    }

    // Backend process: load folder tracks for built-in track picker
    Process {
        id: folderBrowseProc
        property string buffer: ""
        stdout: SplitParser { onRead: line => folderBrowseProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            try {
                const data = JSON.parse(folderBrowseProc.buffer.trim() || "{}")
                if (data.ok && Array.isArray(data.tracks))
                    svc.libraryTracks = data.tracks
            } catch (e) {}
        }
    }

    // Backend process: playlist & library config mutations
    Process {
        id: mutateProc
        property string buffer: ""
        property bool handled: false
        property string actionKind: ""
        stdout: SplitParser {
            onRead: line => {
                mutateProc.buffer += line + "\n"
                mutateProc.tryConsume(line)
            }
        }
        onRunningChanged: if (running) { buffer = ""; handled = false }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    svc.handleMutationResult(mutateProc.actionKind, data)
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (mutateProc.handled) return
            try {
                const data = JSON.parse(mutateProc.buffer.trim() || "{}")
                mutateProc.handled = true
                svc.handleMutationResult(mutateProc.actionKind, data)
            } catch (e) {
                if (mutateProc.actionKind === "delete" || mutateProc.actionKind === "toggle-favorite")
                    svc.refreshLibrary()
            }
        })
    }

    // Backend process: batch add-tracks over stdin JSON
    Process {
        id: batchAddProc
        stdinEnabled: true
        property string buffer: ""
        property bool handled: false
        property string payloadLine: ""
        stdout: SplitParser {
            onRead: line => {
                batchAddProc.buffer += line + "\n"
                batchAddProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            if (running) {
                buffer = ""
                handled = false
                if (payloadLine.length > 0) write(payloadLine)
            }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && "ok" in data) {
                    handled = true
                    svc.handleMutationResult("add", data)
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (batchAddProc.handled) return
            try {
                const data = JSON.parse(batchAddProc.buffer.trim() || "{}")
                batchAddProc.handled = true
                svc.handleMutationResult("add", data)
            } catch (e) {}
        })
    }

    // Backend process: play history recorder
    Process {
        id: playRecordProc
        property string pendingPath: ""
        onExited: {
            if (playRecordProc.pendingPath.length > 0) {
                const next = playRecordProc.pendingPath
                playRecordProc.pendingPath = ""
                playRecordProc.command = ["python3", svc.backendScript, "record-play", next]
                playRecordProc.running = true
            }
        }
    }

    // Backend process: throttled session state persistence per profile
    Process {
        id: sessionSaveProc
        stdinEnabled: true
        property string payloadLine: ""
        property bool dirty: false
        onRunningChanged: {
            if (running && payloadLine.length > 0) write(payloadLine)
        }
        onExited: {
            if (sessionSaveProc.dirty) {
                sessionSaveProc.dirty = false
                svc.flushSessionState()
            }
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
            queuePaths: (playQueue || []).map(t => t && t.path ? t.path : "").filter(Boolean)
        }
        if (sessionSaveProc.running) {
            sessionSaveProc.dirty = true
            return
        }
        sessionSaveProc.payloadLine = JSON.stringify(payload) + "\n"
        sessionSaveProc.command = ["python3", backendScript, "save-state", "--stdin"]
        sessionSaveProc.running = true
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
        if (!enabled || scanIndexProc.running) return
        scanIndexProc.command = ["python3", "-u", backendScript, "scan-index", effectiveFolder, "--progress"]
        scanIndexProc.running = true
    }

    function cancelIndexScan() {
        if (!scanIndexProc.running) return
        scanIndexProc.cancelled = true
        scanIndexProc.running = false
        indexing = false
        indexPhase = ""
        indexPercent = -1
        indexCurrentFolder = ""
        showFeedback("Indexation interrompue")
        refreshLibrary()
    }

    function startBatchEnrich(limit, force) {
        if (enrichProc.running || scanIndexProc.running) return
        const lim = (typeof limit === "number" && limit > 0) ? Math.round(limit) : 200
        let cmd = ["python3", "-u", backendScript, "enrich-batch", "--progress", "--limit", String(lim)]
        if (force) cmd.push("--force")
        enrichProc.command = cmd
        enrichProc.running = true
    }

    function cancelEnrich() {
        if (!enrichProc.running) return
        enrichProc.cancelled = true
        enrichProc.running = false
        enriching = false
        enrichPercent = -1
        enrichCurrentItem = ""
        showFeedback(tr("musicService.enrichmentStopped", null, "Enrichissement interrompu"))
        refreshLibrary()
        enrichFinished()
    }

    function cancelBackgroundWork() {
        if (indexing) cancelIndexScan()
        else if (enriching) cancelEnrich()
    }

    function enrichSingleTrack(trackPath, useFingerprint) {
        if (!trackPath || enrichTrackProc.running) return
        enrichTrackProc.usedFingerprint = !!useFingerprint
        showFeedback(useFingerprint ? "Analyse empreinte audio (fpcalc / AcoustID)…" : "Recherche en ligne (jaquette & genre)…")
        let cmd = ["python3", backendScript, "enrich-track", trackPath]
        if (useFingerprint) cmd.push("--fingerprint")
        enrichTrackProc.command = cmd
        enrichTrackProc.running = true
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
        if (queryTracksProc.running && queryTracksProc.appendMode && queryTracksProc.requestedPage === pageIdx) return
        _wantedTrackPage = pageIdx
        if (!queryTracksProc.running && !trackPageFetchTimer.running) trackPageFetchTimer.start()
    }

    function ensureGroupPage(pageIdx) {
        if (!enabled || !isIndexedPlaylist || viewMode === "tracks" || pageIdx < 0) return
        if (pageIdx * groupsPageSize >= totalGroupsCount && totalGroupsCount > 0) return
        if (_groupsPages[pageIdx]) return
        if (queryGroupsProc.running && queryGroupsProc.appendMode && queryGroupsProc.requestedPage === pageIdx) return
        _wantedGroupPage = pageIdx
        if (!queryGroupsProc.running && !groupPageFetchTimer.running) groupPageFetchTimer.start()
    }

    function _fetchTracksPageNow(pageIdx) {
        if (!enabled || !isIndexedPlaylist || pageIdx < 0) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const off = pageIdx * tracksPageSize
        queryTracksProc.appendMode = true
        queryTracksProc.jumpMode = false
        queryTracksProc.requestedPage = pageIdx
        queryTracksProc.autoPlayFirst = false
        queryTracksProc.command = [
            "python3", backendScript, "query-tracks",
            plId, String(off), String(tracksPageSize), sortMode || "custom", activeSearchQuery || "", effectiveFolder
        ]
        queryTracksProc.running = true
    }

    function _fetchGroupsPageNow(pageIdx) {
        if (!enabled || !isIndexedPlaylist || viewMode === "tracks" || pageIdx < 0) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const off = pageIdx * groupsPageSize
        queryGroupsProc.appendMode = true
        queryGroupsProc.jumpMode = false
        queryGroupsProc.requestedPage = pageIdx
        queryGroupsProc.command = [
            "python3", backendScript, "query-groups",
            plId, viewMode, String(off), String(groupsPageSize), activeSearchQuery || "", effectiveFolder
        ]
        queryGroupsProc.running = true
    }

    // M1 view cache & scroll position memory across Albums <-> Folders <-> Tracks <-> Detail
    function _groupsCacheKey(mode) {
        return (currentPlaylistId || "__folder__") + "|" + (activeSearchQuery || "") + "|" + (mode || viewMode)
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
        if (!isIndexedPlaylist || (viewMode !== "albums" && viewMode !== "folders")) return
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
        if (!isIndexedPlaylist || (mode !== "albums" && mode !== "folders")) return false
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
        if (listProc.running) { listProc.pendingRefresh = true; return }
        listProc.command = ["python3", backendScript, "list", effectiveFolder, "--fast"]
        listProc.running = true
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
        if (queryTracksProc.running) queryTracksProc.running = false
        queryTracksProc.appendMode = false
        queryTracksProc.jumpMode = !!letter
        queryTracksProc.requestedPage = 0
        queryTracksProc.autoPlayFirst = !!autoPlay
        let cmd = [
            "python3", backendScript, "query-tracks",
            plId, "0", String(tracksPageSize), sortMode || "custom", activeSearchQuery || "", effectiveFolder
        ]
        if (letter) cmd.push("--letter", String(letter))
        queryTracksProc.command = cmd
        queryTracksProc.running = true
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
        if (queryGroupsProc.running) queryGroupsProc.running = false
        queryGroupsProc.appendMode = false
        queryGroupsProc.jumpMode = !!letter
        queryGroupsProc.requestedPage = 0
        let cmd = [
            "python3", backendScript, "query-groups",
            plId, viewMode, "0", String(groupsPageSize), activeSearchQuery || "", effectiveFolder
        ]
        if (letter) cmd.push("--letter", String(letter))
        queryGroupsProc.command = cmd
        queryGroupsProc.running = true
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
        if (queryGroupTracksProc.running) queryGroupTracksProc.running = false
        queryGroupTracksProc.autoPlayOnLoad = !!autoPlay
        queryGroupTracksProc.command = [
            "python3", backendScript, "query-group-tracks",
            plId, viewMode, groupKey, effectiveFolder
        ]
        queryGroupTracksProc.running = true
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
        if (libraryTracks.length === 0 && !folderBrowseProc.running) {
            folderBrowseProc.command = ["python3", backendScript, "query-tracks", "__folder__", "0", "300", "custom", "", effectiveFolder]
            folderBrowseProc.running = true
        }
    }

    function loadPlaylistById(plId, autoPlay) {
        if (!plId) return
        currentPlaylistId = plId
        if (plId === "__folder__" || plId === "smart:lossless") {
            loadIndexedTracks(false, autoPlay)
            return
        }
        if (loadProc.running) loadProc.running = false
        loadProc.autoPlayFirst = !!autoPlay
        loadProc.command = ["python3", backendScript, "load", plId, effectiveFolder]
        loadProc.running = true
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
        if (mutateProc.running) return
        mutateProc.actionKind = kind
        mutateProc.command = ["python3", backendScript].concat(args)
        mutateProc.running = true
    }

    function runBatchAdd(playlistId, paths) {
        if (batchAddProc.running) return
        batchAddProc.payloadLine = JSON.stringify({ paths: paths }) + "\n"
        batchAddProc.command = ["python3", backendScript, "add-tracks", playlistId, "--stdin"]
        batchAddProc.running = true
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
        let targetMode = (mode === "folders" || mode === "albums")
            ? mode
            : (viewMode === "folders" ? "folders" : ((track.album || track.albumKey) ? "albums" : "folders"))

        let key = ""
        if (targetMode === "folders") {
            key = trackDir ? ("dir:" + trackDir.toLowerCase()) : MusicLogic.findGroupKeyForTrack(tracks, track, "folders")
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
            : (track.album || MusicLogic.folderBaseName(trackDir) || "Album")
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
        if (randomProc.running) return
        const plId = currentPlaylistId === "smart:lossless" ? "smart:lossless" : "__folder__"
        const curPath = currentTrack ? (currentTrack.path || "") : ""
        randomProc.command = [
            "python3", backendScript, "query-random",
            plId, "50", activeSearchQuery || "", curPath, effectiveFolder
        ]
        randomProc.running = true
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
        if (playRecordProc.running) {
            playRecordProc.pendingPath = trackPath
            return
        }
        playRecordProc.command = ["python3", backendScript, "record-play", trackPath]
        playRecordProc.running = true
    }

    function startWaveformExtraction(trackPath) {
        if (!trackPath) return
        if (trackPath === waveformForPath && waveformBars.length > 0) return
        if (waveProc.running) {
            _queuedWavePath = trackPath
            return
        }
        waveformLoading = true
        waveProc.pendingPath = trackPath
        waveProc.command = ["python3", backendScript, "waveform", trackPath, "120"]
        waveProc.running = true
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
            statusMessage = track && track.empty ? "Fichier audio vide (0 octet)." : "Fichier introuvable."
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
            statusMessage = tr.empty ? "Fichier audio vide (0 octet)." : "Fichier introuvable."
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

    Component.onCompleted: {
        if (enabled) refreshLibrary()
    }
    Component.onDestruction: {
        flushSessionState()
    }
}

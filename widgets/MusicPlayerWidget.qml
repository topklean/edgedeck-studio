import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../core"
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "MusicPlayer.js" as MusicLogic

Design.EdgeSurface {
    id: root
    required property var theme
    property var audioRouting: null
    property string widgetId: ""
    property string label: ""
    property string folderPath: ""
    property string defaultMusicDir: ""
    property string preferencesJson: "{}"
    property bool activePage: false
    property var navigation: null
    property bool frameless: false
    property bool preview: false
    property int libraryRevision: 0

    signal activePlaylistSelected(string playlistId)
    signal settingRequested(string key, var value)
    signal libraryChanged()

    property int _ignoreNextLibraryRevision: 0
    onLibraryRevisionChanged: {
        if (preview || !libraryLoaded) return
        if (_ignoreNextLibraryRevision > 0) {
            _ignoreNextLibraryRevision--
            return
        }
        refreshLibrary()
    }
    function notifySharedLibraryChanged() {
        if (preview) return
        _ignoreNextLibraryRevision++
        libraryChanged()
    }

    readonly property var playlistDrawer: playlistDrawerItem
    readonly property var prefs: JSON.parse(MusicLogic.preferences(preferencesJson))
    readonly property color accentCol: theme.accent
    readonly property color secondaryCol: theme.secondary || theme.accent
    readonly property color surfaceCol: theme.surface
    readonly property color panelCol: theme.panel
    readonly property color borderCol: theme.border
    readonly property color mutedCol: theme.muted
    readonly property color textCol: theme.text
    readonly property string effectiveFolder: folderPath.length > 0 ? folderPath : defaultMusicDir
    readonly property string sourcesJson: MusicLogic.buildSourcesJson(prefs.extraFolders, prefs.excludedFolders, prefs.useDefaultMusicDir)
    readonly property string backendScript: Quickshell.shellDir + "/backend/music_library.py"

    // Layout responsiveness & adjustable split (same ergonomics as Twitch FavoritesPage)
    readonly property bool wideLayout: width >= 430
    readonly property bool compactHeight: height < 190
    property real splitRatio: 0.56
    property bool playlistOpen: true
    property bool userToggledPlaylist: false
    readonly property bool showSidePlaylist: wideLayout && (userToggledPlaylist ? playlistOpen : prefs.showPlaylist)
    readonly property bool showOverlayPlaylist: !wideLayout && playlistOpen && userToggledPlaylist
    property string activeWaveformStyle: prefs.waveformStyle

    // Playback & library state
    property var playlists: []
    property string currentPlaylistId: ""
    property string currentPlaylistName: ""
    property bool currentPlaylistEditable: false
    property bool currentPlaylistIsSmart: false
    property real currentPlaylistDuration: 0
    property var tracks: []
    property var favoritesMap: ({})
    property var playQueue: []
    property var activeQueuedTrack: null
    property bool queuePanelOpen: false
    property int currentIndex: -1
    property string searchQuery: ""
    property string sortMode: prefs.sortMode
    property string viewMode: prefs.viewMode
    property string selectedGroupKey: ""
    property var contextTrack: null
    property int contextTrackIndex: -1
    property bool shuffle: prefs.shuffle
    property string repeatMode: prefs.repeatMode
    property var shuffleOrder: []
    property real volumeLevel: prefs.volume / 100.0
    property bool muted: false
    property string statusMessage: ""
    property string feedbackMessage: ""
    property bool libraryLoaded: false
    property int consecutiveErrors: 0
    property bool _sessionRestored: false
    property string _pendingResumeTrackPath: ""
    property real _pendingResumePositionMs: 0
    property real _restoredPreviewPosMs: 0

    // Waveform state
    property var waveformBars: MusicLogic.demoWaveform(96)
    property string waveformForPath: ""
    property bool waveformLoading: false
    property real livePhase: 0
    property bool scrubbing: false
    property real scrubRatio: 0

    // Inline playlist creation / rename / export / deletion / target picker / drag-reorder state
    property bool creatingPlaylist: false
    property string confirmDeleteId: ""
    property string renamingPlaylistId: ""
    property string exportingPlaylistId: ""
    property bool addingTracksMode: false
    property string addSearchQuery: ""
    property bool targetPickerOpen: false
    property var pendingAddPaths: []
    property string pendingAddLabel: ""
    property var libraryTracks: []
    property string lastTargetPlaylistId: ""
    property int dragTrackFrom: -1
    property int dragTrackTo: -1
    property real dragPointerY: 0
    property string dragTrackTitle: ""
    readonly property bool trackDragActive: dragTrackFrom >= 0
    readonly property bool canReorderTracks: !preview && !addingTracksMode && viewMode === "tracks" && !currentPlaylistIsSmart && searchQuery.length === 0 && sortMode === "custom" && tracks.length > 1
    readonly property bool currentTrackIsFavorite: !preview && MusicLogic.isFavoriteTrack(favoritesMap, currentTrack)
    readonly property var groupedCollections: {
        const src = preview ? MusicLogic.demoTracks() : tracks
        if (viewMode === "albums") return MusicLogic.groupTracksByAlbum(src, searchQuery)
        if (viewMode === "folders") return MusicLogic.groupTracksByFolder(src, searchQuery)
        return []
    }
    readonly property var activeGroup: {
        if (viewMode === "tracks" || !selectedGroupKey) return null
        return groupedCollections.find(g => g && g.key === selectedGroupKey) || null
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
        onTriggered: root.feedbackMessage = ""
    }

    readonly property var managedPlaylists: {
        if (!Array.isArray(playlists)) return []
        return playlists.filter(p => p && p.kind === "managed")
    }
    readonly property string quickAddPlaylistId: {
        if (lastTargetPlaylistId && managedPlaylists.some(p => p.id === lastTargetPlaylistId))
            return lastTargetPlaylistId
        return managedPlaylists.length > 0 ? managedPlaylists[0].id : ""
    }
    readonly property var currentTrackPathsSet: {
        const s = {}
        for (let i = 0; i < tracks.length; i++) {
            if (tracks[i] && tracks[i].path) s[tracks[i].path] = true
        }
        return s
    }
    readonly property var filteredLibraryTracks: MusicLogic.filterTracks(libraryTracks, addSearchQuery)

    // Sync initial preference defaults when not yet overridden in session
    property bool _prefsInitialized: false
    property string _lastPrefsActivePlaylist: ""
    onPrefsChanged: {
        if (!_prefsInitialized) {
            shuffle = prefs.shuffle
            repeatMode = prefs.repeatMode
            volumeLevel = prefs.volume / 100.0
            splitRatio = prefs.splitRatio
            sortMode = prefs.sortMode
            viewMode = prefs.viewMode
            _lastPrefsActivePlaylist = prefs.activePlaylist || ""
            if (prefs.activePlaylist && !currentPlaylistId) currentPlaylistId = prefs.activePlaylist
            _prefsInitialized = true
        } else if (!preview && libraryLoaded) {
            const incomingPl = prefs.activePlaylist || ""
            if (incomingPl !== _lastPrefsActivePlaylist) {
                _lastPrefsActivePlaylist = incomingPl
                if (incomingPl && incomingPl !== currentPlaylistId) {
                    confirmDeleteId = ""
                    renamingPlaylistId = ""
                    exportingPlaylistId = ""
                    addingTracksMode = false
                    targetPickerOpen = false
                    queuePanelOpen = false
                    selectedGroupKey = ""
                    contextTrack = null
                    contextTrackIndex = -1
                    currentPlaylistId = incomingPl
                    loadPlaylistById(incomingPl, false)
                }
            }
            if (prefs.sortMode && prefs.sortMode !== sortMode)
                sortMode = prefs.sortMode
            if (prefs.viewMode && prefs.viewMode !== viewMode) {
                viewMode = prefs.viewMode
                selectedGroupKey = ""
            }
        }
        activeWaveformStyle = prefs.waveformStyle
        if (preview) {
            splitRatio = prefs.splitRatio
            sortMode = prefs.sortMode
            viewMode = prefs.viewMode
            waveCanvas.requestPaint()
        }
    }

    readonly property var currentTrack: {
        if (preview) return MusicLogic.demoTracks()[0]
        if (activeQueuedTrack && activeQueuedTrack.path) return activeQueuedTrack
        if (currentIndex >= 0 && currentIndex < tracks.length) return tracks[currentIndex]
        return null
    }
    readonly property var upNextInfo: {
        if (preview) {
            const d = MusicLogic.demoTracks()
            return MusicLogic.peekNextTrack(d, 0, "all", false, [], [])
        }
        return MusicLogic.peekNextTrack(tracks, currentIndex, repeatMode, shuffle, shuffleOrder, playQueue)
    }
    readonly property string upNextText: MusicLogic.formatUpNext(upNextInfo)
    readonly property var filteredTracks: {
        if (preview) return MusicLogic.sortTracks(MusicLogic.filterTracks(MusicLogic.demoTracks(), ""), sortMode)
        return MusicLogic.sortTracks(MusicLogic.filterTracks(tracks, searchQuery), sortMode)
    }
    readonly property var engine: engineLoader.item
    readonly property bool isPlaying: !preview && !!engine && engine.playing
    readonly property real durationMs: {
        if (preview) return 238000
        if (engine && engine.duration > 0) return engine.duration
        if (currentTrack && currentTrack.duration > 0) return currentTrack.duration * 1000
        return 0
    }
    readonly property real positionMs: {
        if (preview) return 91000
        if (scrubbing && durationMs > 0) return scrubRatio * durationMs
        if (engine && engine.position > 0) return engine.position
        return _restoredPreviewPosMs > 0 ? _restoredPreviewPosMs : 0
    }
    readonly property real progressRatio: {
        if (scrubbing) return scrubRatio
        return durationMs > 0 ? Math.max(0, Math.min(1, positionMs / durationMs)) : 0
    }
    readonly property string displayTitle: {
        if (preview) return "Midnight Pulse"
        if (engine && engine.metaTitle) return engine.metaTitle
        if (currentTrack && currentTrack.title) return currentTrack.title
        return tracks.length > 0 ? "Sélectionne une piste" : "Aucune piste chargée"
    }
    readonly property string displayArtist: {
        if (preview) return "EdgeDeck Audio · Playlist Studio"
        const a = (engine && engine.metaArtist) || (currentTrack ? currentTrack.artist : "")
        const al = (engine && engine.metaAlbum) || (currentTrack ? currentTrack.album : "")
        if (a && al) return a + " · " + al
        if (a) return a
        if (al) return al
        return currentPlaylistName || effectiveFolder || "Dossier musical"
    }
    readonly property string formatTag: MusicLogic.formatTrackBadge(currentTrack)
    readonly property string currentCoverUrl: {
        if (preview) return ""
        return (currentTrack && currentTrack.coverUrl) ? currentTrack.coverUrl : ""
    }
    readonly property real liveLevel: {
        if (preview) return 0
        return MusicLogic.liveEnvelopeAt(waveformBars, progressRatio, muted ? 0 : volumeLevel, isPlaying, livePhase)
    }

    color: frameless ? theme.panel : Tokens.widgetFill(theme, theme.panel, false)
    border.color: theme.border
    border.width: Tokens.widgetBorder(theme, 1, frameless)
    radius: frameless ? Tokens.widgetRadius : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    clip: true

    onActivePageChanged: {
        if (!preview && !activePage && !prefs.continueOffPage && engine && engine.playing)
            engine.pause()
    }
    onEffectiveFolderChanged: {
        if (!preview && libraryLoaded) refreshLibrary()
    }
    onSourcesJsonChanged: {
        if (!preview && libraryLoaded) refreshLibrary()
    }

    // Isolated QtMultimedia engine: never instantiated in Studio previews.
    Loader {
        id: engineLoader
        active: !root.preview && !!root.audioRouting
        onActiveChanged: syncEngine()
        Component.onCompleted: syncEngine()
        function syncEngine() {
            if (active) {
                if (status === Loader.Ready && item) return
                setSource(Qt.resolvedUrl("MusicPlayerEngine.qml"), {
                    audioRouting: root.audioRouting,
                    widgetId: root.widgetId,
                    volume: root.volumeLevel,
                    userMuted: root.muted
                })
            } else {
                source = ""
            }
        }
        onLoaded: {
            item.audioRouting = Qt.binding(() => root.audioRouting)
            item.widgetId = Qt.binding(() => root.widgetId)
            item.volume = root.volumeLevel
            item.userMuted = root.muted
            if (root._restoredPreviewPosMs > 0 && root.currentTrack && root.currentTrack.url && !item.sourceUrl) {
                item.loadAtPosition(root.currentTrack.url, root._restoredPreviewPosMs, false)
            }
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("[EdgeDeck music] failed to load MusicPlayerEngine.qml")
                root.statusMessage = "Moteur QtMultimedia indisponible."
            }
        }
    }

    Connections {
        target: root.engine
        function onTrackEnded() {
            root.consecutiveErrors = 0
            root.handleTrackEnded()
        }
        function onErrorOccurred(msg) {
            root.statusMessage = msg
            root.consecutiveErrors++
            if (root.tracks.length > 1 && root.consecutiveErrors < Math.min(5, root.tracks.length)) {
                root.statusMessage = "Piste illisible, passage à la suivante…"
                skipBrokenTimer.restart()
            }
        }
        function onPositionChanged() { waveCanvas.requestPaint() }
        function onPlayingChanged() {
            if (root.isPlaying) {
                root.consecutiveErrors = 0
                root.statusMessage = ""
                root._restoredPreviewPosMs = 0
            } else {
                root.scheduleSaveSession(true)
            }
            waveCanvas.requestPaint()
        }
        function onVolumeChanged() {
            if (root.engine && Math.abs(root.engine.volume - root.volumeLevel) > 0.005)
                root.volumeLevel = root.engine.volume
        }
    }

    Timer {
        id: skipBrokenTimer
        interval: 250
        repeat: false
        onTriggered: root.playNext(false)
    }

    // Gentle live animation timer, active only during real playback when visible and needed.
    Timer {
        id: liveTimer
        interval: 60
        repeat: true
        running: !root.preview && root.visible && root.isPlaying && (root.prefs.waveformMode === "live" || root.prefs.waveformMode === "both")
        onTriggered: {
            root.livePhase += 0.28
            waveCanvas.requestPaint()
        }
    }

    // Backend process: list playlists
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
                root.playlists = data.playlists
                if (Array.isArray(data.favoritesPaths))
                    root.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
                let sessionPlId = ""
                if (!root._sessionRestored && root.prefs.resumeSession && data.session && typeof data.session === "object") {
                    root._sessionRestored = true
                    const st = MusicLogic.normalizeSessionState(data.session)
                    if (st.playlistId) sessionPlId = st.playlistId
                    if (st.trackPath) {
                        root._pendingResumeTrackPath = st.trackPath
                        root._pendingResumePositionMs = st.positionMs
                    }
                    if (Array.isArray(st.queueTracks) && st.queueTracks.length > 0)
                        root.playQueue = st.queueTracks
                    root.shuffle = st.shuffle
                    root.repeatMode = st.repeatMode
                    root.muted = st.muted
                    root.setVolume(st.volume / 100.0)
                } else {
                    root._sessionRestored = true
                }
                const preferred = root.currentPlaylistId || sessionPlId || root.prefs.activePlaylist
                const found = data.playlists.find(p => p.id === preferred)
                const chosen = found ? found.id : (data.playlists.length > 0 ? data.playlists[0].id : "__folder__")
                root.loadPlaylistById(chosen, false)
            } else {
                root.statusMessage = "Impossible de lire la bibliothèque."
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (!listProc.handled) {
                try {
                    const data = JSON.parse(listProc.buffer.trim() || "{}")
                    listProc.handled = true
                    listProc.applyResult(data)
                } catch (e) {
                    root.statusMessage = "Erreur bibliothèque audio."
                }
            }
            if (listProc.pendingRefresh) {
                listProc.pendingRefresh = false
                root.refreshLibrary()
            }
        })
    }

    // Backend process: load playlist tracks
    Process {
        id: loadProc
        property string buffer: ""
        property bool handled: false
        property bool pendingRefresh: false
        property bool autoPlayFirst: false
        stdout: SplitParser {
            onRead: line => {
                loadProc.buffer += line + "\n"
                loadProc.tryConsume(line)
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
            if (data.ok && Array.isArray(data.tracks)) {
                const prevPath = root.currentTrack ? root.currentTrack.path : ""
                root.currentPlaylistId = data.playlistId || root.currentPlaylistId
                root.currentPlaylistName = data.name || ""
                root.currentPlaylistEditable = !!data.editable
                root.currentPlaylistIsSmart = !!data.isSmart || MusicLogic.isSmartPlaylistId(root.currentPlaylistId)
                root.currentPlaylistDuration = Number(data.totalDuration) || 0
                if (Array.isArray(data.favoritesPaths))
                    root.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
                if (data.editable && root.currentPlaylistId) root.lastTargetPlaylistId = root.currentPlaylistId
                if (root.currentPlaylistId === "__folder__") root.libraryTracks = data.tracks
                root.tracks = data.tracks
                root.statusMessage = ""

                // Session resume on first load (paused at saved track & timestamp)
                if (root._pendingResumeTrackPath.length > 0) {
                    const resumePath = root._pendingResumeTrackPath
                    const resumePos = root._pendingResumePositionMs
                    root._pendingResumeTrackPath = ""
                    root._pendingResumePositionMs = 0
                    const resumedIdx = data.tracks.findIndex(t => t && t.path === resumePath)
                    if (resumedIdx >= 0) {
                        root.currentIndex = resumedIdx
                        root.activeQueuedTrack = null
                        root._restoredPreviewPosMs = resumePos
                        const tr = data.tracks[resumedIdx]
                        root.requestWaveformFor(tr)
                        if (root.engine && tr && tr.url)
                            root.engine.loadAtPosition(tr.url, resumePos, false)
                        if (root.shuffle) root.rebuildShuffle()
                        waveCanvas.requestPaint()
                        return
                    }
                }

                const kept = prevPath ? data.tracks.findIndex(t => t.path === prevPath) : -1
                if (kept >= 0) {
                    root.currentIndex = kept
                } else if (data.tracks.length > 0) {
                    root.currentIndex = 0
                    if (loadProc.autoPlayFirst) root.playIndex(0, true)
                    else root.requestWaveformFor(data.tracks[0])
                } else {
                    root.currentIndex = -1
                }
                if (root.shuffle) root.rebuildShuffle()
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (loadProc.handled) return
            try {
                const data = JSON.parse(loadProc.buffer.trim() || "{}")
                loadProc.handled = true
                loadProc.applyResult(data)
            } catch (e) {
                root.statusMessage = "Erreur chargement playlist."
            }
        })
    }

    // Backend process: extract waveform for active track
    Process {
        id: waveProc
        property string buffer: ""
        property string pendingPath: ""
        stdout: SplitParser { onRead: line => waveProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            root.waveformLoading = false
            try {
                const data = JSON.parse(waveProc.buffer.trim() || "{}")
                if (data.ok && Array.isArray(data.bars) && data.bars.length > 0) {
                    root.waveformBars = data.bars
                    root.waveformForPath = data.path || waveProc.pendingPath
                    waveCanvas.requestPaint()
                }
            } catch (e) {}
            if (root._queuedWavePath && root._queuedWavePath !== root.waveformForPath) {
                const next = root._queuedWavePath
                root._queuedWavePath = ""
                root.startWaveformExtraction(next)
            }
        }
    }
    property string _queuedWavePath: ""

    // Backend process: load folder tracks for the built-in track picker (no external dialog needed)
    Process {
        id: folderBrowseProc
        property string buffer: ""
        stdout: SplitParser { onRead: line => folderBrowseProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            try {
                const data = JSON.parse(folderBrowseProc.buffer.trim() || "{}")
                if (data.ok && Array.isArray(data.tracks)) {
                    root.libraryTracks = data.tracks
                }
            } catch (e) {}
        }
    }

    function openBuiltInTrackPickerFor(plId) {
        if (preview) return
        if (plId && plId !== currentPlaylistId) {
            loadPlaylistById(plId, false)
            activePlaylistSelected(plId)
        }
        playlistDrawerItem.opened = false
        addingTracksMode = true
        creatingPlaylist = false
        confirmDeleteId = ""
        addSearchQuery = ""
        if (libraryTracks.length === 0 && !folderBrowseProc.running) {
            folderBrowseProc.command = ["python3", backendScript, "load", "__folder__", effectiveFolder, "--sources", sourcesJson]
            folderBrowseProc.running = true
        }
    }

    function openBuiltInTrackPicker() {
        if (preview || !currentPlaylistEditable) return
        addingTracksMode = !addingTracksMode
        creatingPlaylist = false
        confirmDeleteId = ""
        addSearchQuery = ""
        if (addingTracksMode && libraryTracks.length === 0 && !folderBrowseProc.running) {
            folderBrowseProc.command = ["python3", backendScript, "load", "__folder__", effectiveFolder, "--sources", sourcesJson]
            folderBrowseProc.running = true
        }
    }

    function commitTrackReorder(fromIdx, toIdx) {
        if (preview || fromIdx < 0 || toIdx < 0 || fromIdx === toIdx) return
        const res = MusicLogic.reorderTracks(tracks, fromIdx, toIdx, currentIndex)
        if (!res.changed) return
        tracks = res.tracks
        currentIndex = res.currentIndex
        if (currentPlaylistId === "__folder__") libraryTracks = res.tracks
        if (shuffle) rebuildShuffle()
        runMutation("reorder", ["move-track", currentPlaylistId || "__folder__", String(fromIdx), String(toIdx), effectiveFolder, "--sources", sourcesJson])
    }

    function addSingleTrackToPlaylist(playlistId, trackPath) {
        if (preview || !playlistId || !trackPath) return
        addTracksToPlaylist(playlistId, [trackPath])
    }

    function addTracksToPlaylist(playlistId, paths) {
        if (preview || !playlistId || !Array.isArray(paths) || paths.length === 0) return
        const clean = paths.filter(p => typeof p === "string" && p.length > 0)
        if (clean.length === 0) return
        lastTargetPlaylistId = playlistId
        targetPickerOpen = false
        pendingAddPaths = []
        pendingAddLabel = ""
        if (clean.length <= 12) {
            runMutation("add", ["add-tracks", playlistId].concat(clean))
        } else {
            runBatchAdd(playlistId, clean)
        }
    }

    function requestAddTracks(paths, label) {
        if (preview || !Array.isArray(paths)) return
        const clean = paths.filter(p => typeof p === "string" && p.length > 0)
        if (clean.length === 0) return
        const targets = managedPlaylists
        if (targets.length === 0) {
            playlistDrawerItem.opened = true
            creatingPlaylist = true
            confirmDeleteId = ""
            renamingPlaylistId = ""
            exportingPlaylistId = ""
            showFeedback("Crée une playlist (.m3u8) pour y ajouter des pistes.")
            return
        }
        if (targets.length === 1) {
            addTracksToPlaylist(targets[0].id, clean)
            return
        }
        pendingAddPaths = clean
        pendingAddLabel = label || (clean.length === 1 ? "1 piste" : (clean.length + " pistes"))
        targetPickerOpen = true
    }

    function toggleFavoriteTrack(trackPath) {
        if (preview || !trackPath) return
        // Optimistic toggle for instant tactile feedback
        const nextMap = Object.assign({}, favoritesMap)
        if (nextMap[trackPath]) delete nextMap[trackPath]
        else nextMap[trackPath] = true
        favoritesMap = nextMap
        runMutation("toggle-favorite", ["toggle-favorite", trackPath])
    }

    function commitRenamePlaylist(playlistId, newName) {
        if (preview || !playlistId) return
        const trimmed = (newName || "").trim()
        renamingPlaylistId = ""
        if (!trimmed) return
        runMutation("rename", ["rename", playlistId, trimmed])
    }

    function duplicatePlaylistAction(playlistId) {
        if (preview || !playlistId) return
        confirmDeleteId = ""
        renamingPlaylistId = ""
        exportingPlaylistId = ""
        runMutation("duplicate", ["duplicate", playlistId, "", effectiveFolder, "--sources", sourcesJson])
    }

    function excludeFolderAction(dirPath) {
        if (preview || !dirPath) return
        const next = MusicLogic.addFolderUnique(prefs.excludedFolders, dirPath, 128)
        selectedGroupKey = ""
        closeTrackMenu()
        settingRequested("excludedFoldersJson", JSON.stringify(next))
        showFeedback("Dossier masqué (réversible dans Studio)")
    }

    function openExportPlaylistPicker(playlistId, playlistName, fmt) {
        if (preview || !playlistId || pickerProc.running) return
        exportingPlaylistId = ""
        pickerProc.mode = "export-playlist"
        pickerProc.exportPlaylistId = playlistId
        pickerProc.exportFormat = fmt || "m3u8"
        pickerProc.command = ["python3", backendScript, "pick-export", playlistName || "playlist", fmt || "m3u8", effectiveFolder]
        pickerProc.running = true
    }

    function cycleSortModeAction() {
        if (preview) return
        const next = MusicLogic.cycleSortMode(sortMode)
        sortMode = next
        settingRequested("sortMode", next)
    }

    function resetSortModeAction() {
        if (preview || sortMode === "custom") return
        sortMode = "custom"
        settingRequested("sortMode", "custom")
    }

    function setViewModeAction(mode) {
        if (preview) return
        const next = MusicLogic.normalizeViewMode(mode) || "tracks"
        viewMode = next
        selectedGroupKey = ""
        contextTrack = null
        contextTrackIndex = -1
        queuePanelOpen = false
        targetPickerOpen = false
        settingRequested("viewMode", next)
    }

    function cycleViewModeAction() {
        setViewModeAction(MusicLogic.cycleViewMode(viewMode))
    }

    function openTrackMenu(track, origIdx) {
        if (preview || !track || !track.path) return
        targetPickerOpen = false
        queuePanelOpen = false
        contextTrack = track
        contextTrackIndex = (typeof origIdx === "number") ? origIdx : -1
    }

    function closeTrackMenu() {
        contextTrack = null
        contextTrackIndex = -1
    }

    function jumpToTrackGroup(track, mode) {
        if (preview || !track || !track.path) return
        const targetMode = mode === "folders" ? "folders" : "albums"
        const key = MusicLogic.findGroupKeyForTrack(tracks, track, targetMode)
        closeTrackMenu()
        searchQuery = ""
        viewMode = targetMode
        selectedGroupKey = key
        settingRequested("viewMode", targetMode)
    }

    function playGroupTracks(groupTracks) {
        if (preview || !Array.isArray(groupTracks) || groupTracks.length === 0) return
        const first = groupTracks[0]
        if (first && typeof first.originalIndex === "number" && first.originalIndex >= 0 && first.originalIndex < tracks.length) {
            playIndex(first.originalIndex, true)
        } else if (first) {
            playQueuedTrack(first, true)
        }
        if (groupTracks.length > 1) {
            playQueue = MusicLogic.enqueueManyNext(playQueue, groupTracks.slice(1))
            showFeedback("Lecture lancée · " + (groupTracks.length - 1) + " piste(s) à suivre")
            scheduleSaveSession(false)
        }
    }

    function enqueueGroupTracks(groupTracks) {
        if (preview || !Array.isArray(groupTracks) || groupTracks.length === 0) return
        const res = MusicLogic.enqueueManyLast(playQueue, groupTracks)
        playQueue = res.queue
        showFeedback(res.added > 0
            ? (res.added + " piste(s) ajoutée(s) à la file")
            : "Déjà dans la file « À suivre »")
        scheduleSaveSession(false)
    }

    function deleteManagedPlaylist(playlistId) {
        if (preview || !playlistId) return
        confirmDeleteId = ""
        renamingPlaylistId = ""
        exportingPlaylistId = ""
        addingTracksMode = false
        // Optimistic UI removal so the drawer updates immediately
        playlists = (playlists || []).filter(p => p && p.id !== playlistId)
        if (currentPlaylistId === playlistId) {
            currentPlaylistId = "__folder__"
            activePlaylistSelected("__folder__")
        }
        runMutation("delete", ["delete", playlistId])
    }

    function handleMutationResult(kind, data) {
        if (data.ok) {
            if (kind === "create" || kind === "import" || kind === "duplicate") {
                if (data.playlistId) {
                    root.currentPlaylistId = data.playlistId
                    root.lastTargetPlaylistId = data.playlistId
                    root._lastPrefsActivePlaylist = data.playlistId
                    root.activePlaylistSelected(data.playlistId)
                }
                if (kind === "duplicate" && data.name)
                    root.showFeedback("Dupliquée : « " + data.name + " »")
                root.refreshLibrary()
                root.notifySharedLibraryChanged()
            } else if (kind === "rename") {
                if (data.playlistId && data.oldPlaylistId === root.currentPlaylistId) {
                    root.currentPlaylistId = data.playlistId
                    root.currentPlaylistName = data.name || root.currentPlaylistName
                    root._lastPrefsActivePlaylist = data.playlistId
                    root.activePlaylistSelected(data.playlistId)
                }
                if (data.name) root.showFeedback("Renommée : « " + data.name + " »")
                root.refreshLibrary()
                root.notifySharedLibraryChanged()
            } else if (kind === "export") {
                const ext = (data.path && data.path.lastIndexOf(".") >= 0) ? data.path.slice(data.path.lastIndexOf(".")).toLowerCase() : ""
                root.showFeedback("Exportée (" + (ext || ".m3u8") + ") · " + (data.count || 0) + " pistes")
            } else if (kind === "toggle-favorite") {
                if (Array.isArray(data.favoritesPaths))
                    root.favoritesMap = MusicLogic.buildFavoritesMap(data.favoritesPaths)
                root.showFeedback(data.favorited ? "Ajoutée aux Favoris" : "Retirée des Favoris")
                if (root.currentPlaylistId === data.playlistId)
                    root.loadPlaylistById(root.currentPlaylistId, false)
                root.refreshPlaylistCounts()
                root.notifySharedLibraryChanged()
            } else if (kind === "delete") {
                root.confirmDeleteId = ""
                root.addingTracksMode = false
                root.refreshLibrary()
                root.notifySharedLibraryChanged()
            } else if (kind === "reorder") {
                root.notifySharedLibraryChanged()
            } else if (kind === "add") {
                const msg = MusicLogic.formatAddFeedback(data.name || "", data.added, data.skippedDuplicates)
                if (msg) root.showFeedback(msg)
                if (data.playlistId === root.currentPlaylistId && (data.added || 0) > 0) {
                    root.loadPlaylistById(root.currentPlaylistId, false)
                }
                if ((data.added || 0) > 0) {
                    root.refreshPlaylistCounts()
                    root.notifySharedLibraryChanged()
                }
            } else {
                root.loadPlaylistById(root.currentPlaylistId, false)
                root.refreshPlaylistCounts()
                root.notifySharedLibraryChanged()
            }
        } else if (data.error) {
            if (data.error === "already-exists")
                root.showFeedback("Une playlist porte déjà ce nom.")
            else
                root.statusMessage = "Opération playlist : " + data.error
            if (kind === "delete" || kind === "toggle-favorite") root.refreshLibrary()
        }
    }

    // Backend process: playlist mutations (create, rename, duplicate, delete, toggle-favorite, add-tracks, remove-track, move-track, import, export)
    Process {
        id: mutateProc
        property string buffer: ""
        property bool handled: false
        property bool pendingRefresh: false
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
                    root.handleMutationResult(mutateProc.actionKind, data)
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (mutateProc.handled) return
            try {
                const data = JSON.parse(mutateProc.buffer.trim() || "{}")
                mutateProc.handled = true
                root.handleMutationResult(mutateProc.actionKind, data)
            } catch (e) {
                if (mutateProc.actionKind === "delete" || mutateProc.actionKind === "toggle-favorite")
                    root.refreshLibrary()
            }
        })
    }

    // Backend process: large batch add-tracks over stdin JSON (no CLI arg length limit)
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
                    root.handleMutationResult("add", data)
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (batchAddProc.handled) return
            try {
                const data = JSON.parse(batchAddProc.buffer.trim() || "{}")
                batchAddProc.handled = true
                root.handleMutationResult("add", data)
            } catch (e) {}
        })
    }

    function runBatchAdd(playlistId, paths) {
        if (preview || batchAddProc.running) return
        batchAddProc.payloadLine = JSON.stringify({ paths: paths }) + "\n"
        batchAddProc.command = ["python3", backendScript, "add-tracks", playlistId, "--stdin"]
        batchAddProc.running = true
    }

    // Backend process: record play count & recents for Smart Views (fire-and-forget)
    Process {
        id: playRecordProc
        property string pendingPath: ""
        onExited: {
            if (playRecordProc.pendingPath.length > 0) {
                const next = playRecordProc.pendingPath
                playRecordProc.pendingPath = ""
                playRecordProc.command = ["python3", root.backendScript, "record-play", next]
                playRecordProc.running = true
            }
        }
    }

    function recordTrackPlay(trackPath) {
        if (preview || !trackPath) return
        if (playRecordProc.running) {
            playRecordProc.pendingPath = trackPath
            return
        }
        playRecordProc.command = ["python3", backendScript, "record-play", trackPath]
        playRecordProc.running = true
    }

    // Backend process: throttled session state persistence per profile (save-state --stdin)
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
                root.flushSessionState()
            }
        }
    }

    Timer {
        id: sessionSaveTimer
        interval: 4000
        repeat: true
        running: !root.preview && root.prefs.resumeSession && root.isPlaying
        onTriggered: root.flushSessionState()
    }

    Timer {
        id: sessionDebounceTimer
        interval: 600
        repeat: false
        onTriggered: root.flushSessionState()
    }

    function scheduleSaveSession(immediate) {
        if (preview || !prefs.resumeSession || !_sessionRestored) return
        if (immediate) {
            sessionDebounceTimer.stop()
            flushSessionState()
        } else {
            sessionDebounceTimer.restart()
        }
    }

    function flushSessionState() {
        if (preview || !prefs.resumeSession || !_sessionRestored) return
        const payload = {
            playlistId: currentPlaylistId || "",
            trackPath: (currentTrack && currentTrack.path) ? currentTrack.path : "",
            positionMs: Math.max(0, Math.round(positionMs || 0)),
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

    // Play Queue ("À suivre") actions
    function enqueueTrackNext(track) {
        if (preview || !track || !track.path) return
        playQueue = MusicLogic.enqueueNext(playQueue, track)
        showFeedback("Jouera juste après : " + (track.title || track.fileName || "piste"))
        scheduleSaveSession(false)
    }

    function enqueueTrackLast(track) {
        if (preview || !track || !track.path) return
        const res = MusicLogic.enqueueLast(playQueue, track)
        playQueue = res.queue
        showFeedback(res.added
            ? ("Ajoutée à la file (" + playQueue.length + ")")
            : "Déjà dans la file « À suivre »")
        scheduleSaveSession(false)
    }

    function removeQueueAt(idx) {
        if (preview) return
        playQueue = MusicLogic.removeFromQueue(playQueue, idx)
        scheduleSaveSession(false)
    }

    function moveQueueAt(fromIdx, toIdx) {
        if (preview) return
        playQueue = MusicLogic.moveQueueItem(playQueue, fromIdx, toIdx)
        scheduleSaveSession(false)
    }

    function clearQueue() {
        if (preview || playQueue.length === 0) return
        playQueue = []
        showFeedback("File « À suivre » vidée")
        scheduleSaveSession(false)
    }

    function playQueuedTrack(track, startImmediately) {
        if (preview || !track || !track.url) {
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
            statusMessage = "Moteur audio non initialisé."
        }
        scheduleSaveSession(false)
        waveCanvas.requestPaint()
    }

    function playQueueAtIndex(idx) {
        if (preview || idx < 0 || idx >= playQueue.length) return
        const tr = playQueue[idx]
        playQueue = MusicLogic.removeFromQueue(playQueue, idx)
        playQueuedTrack(tr, true)
    }

    // Backend process: pick playlist, audio files or export destination from OS dialog
    Process {
        id: pickerProc
        property string buffer: ""
        property string mode: ""
        property string exportPlaylistId: ""
        property string exportFormat: "m3u8"
        stdout: SplitParser { onRead: line => pickerProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            try {
                const data = JSON.parse(pickerProc.buffer.trim() || "{}")
                if (!data.ok) {
                    if (data.message) root.statusMessage = data.message
                    return
                }
                if (pickerProc.mode === "import-playlist" && data.path) {
                    root.runMutation("import", ["import", data.path])
                } else if (pickerProc.mode === "add-files" && Array.isArray(data.paths) && data.paths.length > 0 && root.currentPlaylistEditable) {
                    root.addTracksToPlaylist(root.currentPlaylistId, data.paths)
                } else if (pickerProc.mode === "export-playlist" && data.path && pickerProc.exportPlaylistId) {
                    root.runMutation("export", ["export", pickerProc.exportPlaylistId, data.path, root.effectiveFolder, "--sources", root.sourcesJson])
                }
            } catch (e) {}
        }
    }

    function refreshLibrary() {
        if (preview) return
        libraryLoaded = true
        if (listProc.running) { listProc.pendingRefresh = true; return }
        listProc.command = ["python3", backendScript, "list", effectiveFolder, "--sources", sourcesJson]
        listProc.running = true
    }

    function refreshPlaylistCounts() {
        refreshLibrary()
    }

    function loadPlaylistById(plId, autoPlay) {
        if (preview || !plId) return
        if (loadProc.running) loadProc.running = false
        loadProc.autoPlayFirst = !!autoPlay
        loadProc.command = ["python3", backendScript, "load", plId, effectiveFolder, "--sources", sourcesJson]
        loadProc.running = true
    }

    function runMutation(kind, args) {
        if (preview || mutateProc.running) return
        mutateProc.actionKind = kind
        mutateProc.command = ["python3", backendScript].concat(args)
        mutateProc.running = true
    }

    function openImportPlaylistPicker() {
        if (preview || pickerProc.running) return
        pickerProc.mode = "import-playlist"
        pickerProc.command = ["python3", backendScript, "pick-playlist", effectiveFolder]
        pickerProc.running = true
    }

    function openAddFilesPicker() {
        if (preview || pickerProc.running || !currentPlaylistEditable) return
        pickerProc.mode = "add-files"
        pickerProc.command = ["python3", backendScript, "pick-files", effectiveFolder]
        pickerProc.running = true
    }

    function startWaveformExtraction(trackPath) {
        if (preview || !trackPath) return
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
        shuffleOrder = MusicLogic.buildShuffleOrder(tracks.length, currentIndex)
    }

    function playIndex(idx, startImmediately) {
        if (preview || idx < 0 || idx >= tracks.length) return
        const tr = tracks[idx]
        if (!tr || !tr.url) {
            statusMessage = tr && tr.empty ? "Fichier audio vide (0 octet)." : "Fichier introuvable."
            return
        }
        skipBrokenTimer.stop()
        activeQueuedTrack = null
        _restoredPreviewPosMs = 0
        currentIndex = idx
        statusMessage = ""
        if (shuffle && shuffleOrder.length !== tracks.length) rebuildShuffle()
        requestWaveformFor(tr)
        if (engine) {
            engine.loadAndPlay(tr.url, startImmediately !== false)
            if (startImmediately !== false && tr.path) recordTrackPlay(tr.path)
        } else {
            statusMessage = "Moteur audio non initialisé."
        }
        scheduleSaveSession(false)
        waveCanvas.requestPaint()
    }

    function togglePlayPause() {
        if (preview) return
        if (!engine) {
            statusMessage = "Moteur audio non initialisé."
            return
        }
        if (engine.playing) {
            engine.pause()
        } else if (engine.sourceUrl) {
            engine.play()
        } else if (tracks.length > 0) {
            playIndex(currentIndex >= 0 ? currentIndex : 0, true)
        }
    }

    function playNext(autoEnd) {
        if (preview) return
        if (autoEnd && repeatMode === "one" && engine && (activeQueuedTrack || currentIndex >= 0)) {
            engine.seek(0)
            engine.play()
            return
        }
        if (Array.isArray(playQueue) && playQueue.length > 0) {
            const shifted = MusicLogic.shiftQueue(playQueue)
            playQueue = shifted.queue
            if (shifted.track) {
                playQueuedTrack(shifted.track, true)
                return
            }
        }
        if (tracks.length === 0) {
            if (engine) engine.stop()
            return
        }
        const nextIdx = MusicLogic.nextTrackIndex(currentIndex, tracks.length, repeatMode, shuffle, shuffleOrder, !!autoEnd)
        if (nextIdx >= 0) {
            playIndex(nextIdx, true)
        } else if (engine) {
            activeQueuedTrack = null
            engine.stop()
        }
    }

    function playPrevious() {
        if (preview || tracks.length === 0) return
        const act = MusicLogic.previousTrackAction(currentIndex, positionMs, tracks.length, repeatMode, shuffle, shuffleOrder)
        if (act.restart && engine) {
            engine.seek(0)
            if (!engine.playing) engine.play()
        } else if (act.index >= 0) {
            playIndex(act.index, true)
        }
    }

    function handleTrackEnded() {
        playNext(true)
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
        if (shuffle) rebuildShuffle()
        scheduleSaveSession(false)
    }

    function cycleRepeatMode() {
        repeatMode = MusicLogic.cycleRepeat(repeatMode)
        scheduleSaveSession(false)
    }

    function cycleWaveformStyleAction() {
        if (preview) return
        const next = MusicLogic.cycleWaveformStyle(activeWaveformStyle)
        activeWaveformStyle = next
        settingRequested("waveformStyle", next)
        waveCanvas.requestPaint()
    }

    Component.onCompleted: {
        if (!preview) refreshLibrary()
    }
    Component.onDestruction: {
        if (!preview) flushSessionState()
    }

    // Unified minimalist 24x24 vector icon renderer (consistent 1.8px stroke, round caps/joins)
    component IconGlyph: Canvas {
        id: glyph
        required property string name
        required property color ink
        property real level: 1.0
        implicitWidth: 16
        implicitHeight: 16
        onNameChanged: requestPaint()
        onInkChanged: requestPaint()
        onLevelChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.clearRect(0, 0, width, height)
            c.save()
            c.scale(width / 24, height / 24)
            c.strokeStyle = ink
            c.fillStyle = ink
            c.lineWidth = 1.85
            c.lineCap = "round"
            c.lineJoin = "round"

            if (name === "play") {
                c.beginPath()
                c.moveTo(8.5, 5.8)
                c.lineTo(18.5, 12)
                c.lineTo(8.5, 18.2)
                c.closePath()
                c.fill()
                c.lineWidth = 1.6
                c.stroke()
            } else if (name === "pause") {
                c.lineWidth = 3.2
                c.beginPath(); c.moveTo(9, 6.5); c.lineTo(9, 17.5); c.stroke()
                c.beginPath(); c.moveTo(15, 6.5); c.lineTo(15, 17.5); c.stroke()
            } else if (name === "prev") {
                c.beginPath(); c.moveTo(6.5, 6.5); c.lineTo(6.5, 17.5); c.stroke()
                c.beginPath(); c.moveTo(17.5, 6.8); c.lineTo(10.2, 12); c.lineTo(17.5, 17.2); c.closePath(); c.fill()
            } else if (name === "next") {
                c.beginPath(); c.moveTo(6.5, 6.8); c.lineTo(13.8, 12); c.lineTo(6.5, 17.2); c.closePath(); c.fill()
                c.beginPath(); c.moveTo(17.5, 6.5); c.lineTo(17.5, 17.5); c.stroke()
            } else if (name === "shuffle") {
                c.beginPath(); c.moveTo(4, 7.5); c.lineTo(8.5, 7.5); c.lineTo(14.5, 16.5); c.lineTo(19.5, 16.5); c.stroke()
                c.beginPath(); c.moveTo(4, 16.5); c.lineTo(8.5, 16.5); c.lineTo(14.5, 7.5); c.lineTo(19.5, 7.5); c.stroke()
                c.beginPath(); c.moveTo(17, 5); c.lineTo(19.8, 7.5); c.lineTo(17, 10); c.stroke()
                c.beginPath(); c.moveTo(17, 14); c.lineTo(19.8, 16.5); c.lineTo(17, 19); c.stroke()
            } else if (name === "repeat") {
                c.beginPath(); c.moveTo(16.5, 4.5); c.lineTo(19.5, 7.2); c.lineTo(16.5, 10); c.stroke()
                c.beginPath(); c.moveTo(5, 11); c.lineTo(5, 9.2); c.quadraticCurveTo(5, 7.2, 7, 7.2); c.lineTo(19.2, 7.2); c.stroke()
                c.beginPath(); c.moveTo(7.5, 19.5); c.lineTo(4.5, 16.8); c.lineTo(7.5, 14); c.stroke()
                c.beginPath(); c.moveTo(19, 13); c.lineTo(19, 14.8); c.quadraticCurveTo(19, 16.8, 17, 16.8); c.lineTo(4.8, 16.8); c.stroke()
            } else if (name === "volume") {
                c.beginPath()
                c.moveTo(4.5, 9.5); c.lineTo(8, 9.5); c.lineTo(12.2, 5.8); c.lineTo(12.2, 18.2); c.lineTo(8, 14.5); c.lineTo(4.5, 14.5)
                c.closePath(); c.stroke()
                if (level <= 0.001) {
                    c.beginPath(); c.moveTo(16, 9.5); c.lineTo(20.5, 14.5); c.moveTo(20.5, 9.5); c.lineTo(16, 14.5); c.stroke()
                } else {
                    c.beginPath(); c.arc(13.2, 12, 3.6, -0.68, 0.68); c.stroke()
                    if (level > 0.45) {
                        c.beginPath(); c.arc(13.2, 12, 6.6, -0.68, 0.68); c.stroke()
                    }
                }
            } else if (name === "playlist") {
                c.beginPath(); c.moveTo(4.5, 7); c.lineTo(19.5, 7); c.stroke()
                c.beginPath(); c.moveTo(4.5, 12); c.lineTo(19.5, 12); c.stroke()
                c.beginPath(); c.moveTo(4.5, 17); c.lineTo(13.5, 17); c.stroke()
            } else if (name === "plus") {
                c.beginPath(); c.moveTo(12, 5.5); c.lineTo(12, 18.5); c.moveTo(5.5, 12); c.lineTo(18.5, 12); c.stroke()
            } else if (name === "import") {
                c.beginPath(); c.moveTo(12, 4.5); c.lineTo(12, 14); c.stroke()
                c.beginPath(); c.moveTo(8.5, 10.8); c.lineTo(12, 14.2); c.lineTo(15.5, 10.8); c.stroke()
                c.beginPath(); c.moveTo(5, 15); c.lineTo(5, 17.5); c.quadraticCurveTo(5, 19, 6.5, 19); c.lineTo(17.5, 19); c.quadraticCurveTo(19, 19, 19, 17.5); c.lineTo(19, 15); c.stroke()
            } else if (name === "addTracks") {
                c.beginPath(); c.moveTo(4.5, 7); c.lineTo(15.5, 7); c.stroke()
                c.beginPath(); c.moveTo(4.5, 12); c.lineTo(12.5, 12); c.stroke()
                c.beginPath(); c.moveTo(4.5, 17); c.lineTo(10.5, 17); c.stroke()
                c.beginPath(); c.moveTo(16.5, 12.5); c.lineTo(16.5, 19.5); c.moveTo(13, 16); c.lineTo(20, 16); c.stroke()
            } else if (name === "trash") {
                c.beginPath(); c.moveTo(5.5, 7); c.lineTo(18.5, 7); c.stroke()
                c.beginPath(); c.moveTo(9.5, 7); c.lineTo(9.5, 5.2); c.quadraticCurveTo(9.5, 4.5, 10.2, 4.5); c.lineTo(13.8, 4.5); c.quadraticCurveTo(14.5, 4.5, 14.5, 5.2); c.lineTo(14.5, 7); c.stroke()
                c.beginPath(); c.moveTo(7.5, 7); c.lineTo(8.2, 18); c.quadraticCurveTo(8.3, 19.2, 9.5, 19.2); c.lineTo(14.5, 19.2); c.quadraticCurveTo(15.7, 19.2, 15.8, 18); c.lineTo(16.5, 7); c.stroke()
            } else if (name === "refresh") {
                c.beginPath(); c.arc(12, 12, 6.8, -2.35, 1.85); c.stroke()
                c.beginPath(); c.moveTo(17.5, 5.5); c.lineTo(17.8, 9.2); c.lineTo(14.1, 8.9); c.stroke()
            } else if (name === "back") {
                c.beginPath(); c.moveTo(14.5, 6.5); c.lineTo(9, 12); c.lineTo(14.5, 17.5); c.stroke()
            } else if (name === "up") {
                c.beginPath(); c.moveTo(7, 14.5); c.lineTo(12, 9.5); c.lineTo(17, 14.5); c.stroke()
            } else if (name === "down") {
                c.beginPath(); c.moveTo(7, 9.5); c.lineTo(12, 14.5); c.lineTo(17, 9.5); c.stroke()
            } else if (name === "close") {
                c.beginPath(); c.moveTo(7.5, 7.5); c.lineTo(16.5, 16.5); c.moveTo(16.5, 7.5); c.lineTo(7.5, 16.5); c.stroke()
            } else if (name === "check") {
                c.beginPath(); c.moveTo(5.5, 12.5); c.lineTo(10, 17); c.lineTo(18.5, 7.5); c.stroke()
            } else if (name === "eq") {
                c.lineWidth = 2.4
                c.beginPath(); c.moveTo(7, 18); c.lineTo(7, 11); c.stroke()
                c.beginPath(); c.moveTo(12, 18); c.lineTo(12, 6); c.stroke()
                c.beginPath(); c.moveTo(17, 18); c.lineTo(17, 9); c.stroke()
            } else if (name === "grip") {
                for (let gx of [9, 15]) {
                    for (let gy of [6.5, 12, 17.5]) {
                        c.beginPath(); c.arc(gx, gy, 1.35, 0, Math.PI * 2); c.fill()
                    }
                }
            } else if (name === "heart" || name === "heartFilled") {
                c.beginPath()
                c.moveTo(12, 19.2)
                c.bezierCurveTo(12, 19.2, 4.5, 14.3, 4.5, 9.2)
                c.bezierCurveTo(4.5, 6.4, 6.7, 4.8, 9.0, 4.8)
                c.bezierCurveTo(10.5, 4.8, 11.5, 5.6, 12, 6.7)
                c.bezierCurveTo(12.5, 5.6, 13.5, 4.8, 15.0, 4.8)
                c.bezierCurveTo(17.3, 4.8, 19.5, 6.4, 19.5, 9.2)
                c.bezierCurveTo(19.5, 14.3, 12, 19.2, 12, 19.2)
                c.closePath()
                if (name === "heartFilled") c.fill()
                c.stroke()
            } else if (name === "edit") {
                c.beginPath(); c.moveTo(15.2, 5.2); c.lineTo(18.8, 8.8); c.lineTo(9.2, 18.4); c.lineTo(5.2, 19.2); c.lineTo(6.0, 15.2); c.closePath(); c.stroke()
            } else if (name === "copy") {
                c.beginPath(); c.rect(9, 8.5, 10, 11); c.stroke()
                c.beginPath(); c.moveTo(6.5, 15.5); c.lineTo(5, 15.5); c.lineTo(5, 4.5); c.lineTo(15, 4.5); c.lineTo(15, 6.2); c.stroke()
            } else if (name === "export") {
                c.beginPath(); c.moveTo(12, 14); c.lineTo(12, 4.8); c.stroke()
                c.beginPath(); c.moveTo(8.5, 8.2); c.lineTo(12, 4.6); c.lineTo(15.5, 8.2); c.stroke()
                c.beginPath(); c.moveTo(5, 14.5); c.lineTo(5, 17.5); c.quadraticCurveTo(5, 19, 6.5, 19); c.lineTo(17.5, 19); c.quadraticCurveTo(19, 19, 19, 17.5); c.lineTo(19, 14.5); c.stroke()
            } else if (name === "sort") {
                c.beginPath(); c.moveTo(4.5, 7); c.lineTo(19.5, 7); c.stroke()
                c.beginPath(); c.moveTo(4.5, 12); c.lineTo(15, 12); c.stroke()
                c.beginPath(); c.moveTo(4.5, 17); c.lineTo(10.5, 17); c.stroke()
            } else if (name === "queue") {
                c.beginPath(); c.moveTo(4.5, 6.5); c.lineTo(18.5, 6.5); c.stroke()
                c.beginPath(); c.moveTo(4.5, 11.5); c.lineTo(14.5, 11.5); c.stroke()
                c.beginPath(); c.moveTo(4.5, 16.5); c.lineTo(11.5, 16.5); c.stroke()
                c.beginPath(); c.moveTo(15.5, 13.5); c.lineTo(20, 16.2); c.lineTo(15.5, 18.9); c.closePath(); c.fill()
            } else if (name === "clock") {
                c.beginPath(); c.arc(12, 12, 7.4, 0, Math.PI * 2); c.stroke()
                c.beginPath(); c.moveTo(12, 7.6); c.lineTo(12, 12); c.lineTo(15.2, 14); c.stroke()
            } else if (name === "spark") {
                c.beginPath()
                c.moveTo(12, 4.5); c.lineTo(14.1, 9.9); c.lineTo(19.5, 12); c.lineTo(14.1, 14.1)
                c.lineTo(12, 19.5); c.lineTo(9.9, 14.1); c.lineTo(4.5, 12); c.lineTo(9.9, 9.9); c.closePath()
                c.stroke()
            } else if (name === "hd") {
                c.beginPath(); c.moveTo(12, 4.8); c.lineTo(19, 12); c.lineTo(12, 19.2); c.lineTo(5, 12); c.closePath(); c.stroke()
                c.beginPath(); c.arc(12, 12, 2.2, 0, Math.PI * 2); c.fill()
            } else if (name === "more") {
                for (let mx of [6.5, 12, 17.5]) {
                    c.beginPath(); c.arc(mx, 12, 1.5, 0, Math.PI * 2); c.fill()
                }
            } else if (name === "grid") {
                c.beginPath(); c.rect(5, 5, 5.5, 5.5); c.rect(13.5, 5, 5.5, 5.5); c.rect(5, 13.5, 5.5, 5.5); c.rect(13.5, 13.5, 5.5, 5.5); c.stroke()
            } else if (name === "folder") {
                c.beginPath()
                c.moveTo(4.5, 7.2); c.lineTo(9.8, 7.2); c.lineTo(11.6, 9.2); c.lineTo(19.5, 9.2)
                c.lineTo(19.5, 17.8); c.lineTo(4.5, 17.8); c.closePath(); c.stroke()
            } else if (name === "eyeOff") {
                c.beginPath(); c.moveTo(4.5, 12); c.quadraticCurveTo(12, 5.8, 19.5, 12); c.quadraticCurveTo(12, 18.2, 4.5, 12); c.stroke()
                c.beginPath(); c.arc(12, 12, 2.5, 0, Math.PI * 2); c.stroke()
                c.beginPath(); c.moveTo(5, 5); c.lineTo(19, 19); c.stroke()
            }
            c.restore()
        }
    }

    // Unified minimalist ghost/pill button (harmonized centering for both icons & text labels)
    component PlayerBtn: Button {
        id: pbtn
        property bool activeState: false
        property bool primary: false
        property bool danger: false
        property string tip: ""
        property int btnSize: 26
        property string glyph: ""
        property int glyphSize: 14
        property color glyphColor: primary
            ? (root.theme.black || "#070a10")
            : danger
                ? "#ef7777"
                : activeState
                    ? root.theme.accent
                    : root.theme.muted
        property string caption: ""
        property int captionSize: 10
        property bool captionBold: primary || activeState || danger
        property color captionColor: primary
            ? (root.theme.black || "#070a10")
            : danger
                ? "#ef7777"
                : activeState
                    ? root.theme.accent
                    : root.theme.text
        readonly property bool isTextBtn: caption.length > 0
        implicitWidth: isTextBtn ? Math.max(btnSize + 14, captionMetrics.implicitWidth + 16) : btnSize
        implicitHeight: btnSize
        leftPadding: isTextBtn ? 7 : 0
        rightPadding: isTextBtn ? 7 : 0
        topPadding: 0
        bottomPadding: 0
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        Accessible.name: tip.length > 0 ? tip : caption
        Text {
            id: captionMetrics
            visible: false
            text: pbtn.caption
            font.pixelSize: pbtn.captionSize
            font.bold: pbtn.captionBold
            textFormat: Text.PlainText
        }
        contentItem: Item {
            IconGlyph {
                visible: !pbtn.isTextBtn && pbtn.glyph.length > 0
                anchors.centerIn: parent
                width: pbtn.glyphSize
                height: pbtn.glyphSize
                name: pbtn.glyph
                ink: pbtn.glyphColor
            }
            Text {
                visible: pbtn.isTextBtn
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: pbtn.caption
                color: pbtn.captionColor
                font.pixelSize: pbtn.captionSize
                font.bold: pbtn.captionBold
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
        background: Rectangle {
            radius: pbtn.isTextBtn ? 6 : (height / 2)
            color: pbtn.primary
                ? (pbtn.down ? Qt.darker(root.accentCol, 1.15) : root.accentCol)
                : pbtn.danger
                    ? Qt.rgba(0.94, 0.47, 0.47, pbtn.hovered ? 0.24 : 0.14)
                    : pbtn.activeState
                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                        : pbtn.down
                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.22)
                            : pbtn.hovered
                                ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09)
                                : "transparent"
            border.width: (pbtn.primary || pbtn.activeState || pbtn.danger || pbtn.hovered || pbtn.isTextBtn) ? 1 : 0
            border.color: pbtn.danger
                ? "#ef7777"
                : (pbtn.primary || pbtn.activeState || pbtn.hovered)
                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, pbtn.primary ? 1 : 0.55)
                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.6)
        }
        ToolTip {
            id: pbtnTip
            visible: pbtn.hovered && pbtn.tip.length > 0 && !root.preview
            delay: 350
            text: pbtn.tip
            background: Rectangle {
                color: root.theme.panel
                border.width: 1
                border.color: root.theme.border
                radius: 5
            }
            contentItem: Text {
                text: pbtnTip.text
                color: root.theme.text
                font.pixelSize: 10
                textFormat: Text.PlainText
            }
        }
    }

    // Modern circular/ghost media transport button
    component MediaCtrlBtn: Button {
        id: mbtn
        property string variant: "ghost" // "primary" | "subtle" | "ghost"
        property bool activeState: false
        property int btnSize: 32
        implicitWidth: btnSize
        implicitHeight: btnSize
        padding: 0
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        background: Item {
            // Subtle outer glow on active primary Play/Pause
            Rectangle {
                visible: mbtn.variant === "primary" && (mbtn.hovered || root.isPlaying)
                anchors.centerIn: parent
                width: parent.width + 6
                height: parent.height + 6
                radius: width / 2
                color: root.accentCol
                opacity: mbtn.down ? 0.28 : 0.16
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: mbtn.variant === "primary"
                    ? (mbtn.down ? Qt.darker(root.accentCol, 1.16) : mbtn.hovered ? Qt.lighter(root.accentCol, 1.07) : root.accentCol)
                    : mbtn.variant === "subtle"
                        ? (mbtn.down ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.24)
                           : mbtn.hovered ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.14)
                           : Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.85))
                        : (mbtn.down ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.22)
                           : mbtn.activeState ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                           : mbtn.hovered ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09)
                           : "transparent")
                border.width: mbtn.variant === "primary" ? 0 : (mbtn.hovered || mbtn.activeState || mbtn.variant === "subtle" ? 1 : 0)
                border.color: (mbtn.hovered || mbtn.activeState)
                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, mbtn.hovered ? 0.72 : 0.45)
                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.65)
                scale: mbtn.down ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
            }
            // Small luminous active indicator dot for Shuffle / Repeat
            Rectangle {
                visible: mbtn.variant === "ghost" && mbtn.activeState
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 2
                width: 4; height: 4; radius: 2
                color: root.theme.accent
            }
        }
    }

    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: root.border.width
        radius: Math.max(0, root.radius - root.border.width)

        Item {
            id: splitHost
            anchors.fill: parent

            readonly property int pad: root.compactHeight ? 6 : 8
            readonly property real dividerWidth: Math.min(width, 20)
            readonly property real splitSpace: Math.max(0, width - dividerWidth)
            readonly property real minPlayerWidth: Math.min(240, splitSpace * 0.40)
            readonly property real minPlaylistWidth: Math.min(180, splitSpace * 0.42)
            readonly property real maxPlayerWidth: Math.max(minPlayerWidth, splitSpace - minPlaylistWidth)
            readonly property real splitPlayerWidth: Math.max(minPlayerWidth, Math.min(maxPlayerWidth, Math.round(root.splitRatio * splitSpace)))
            readonly property real playerPaneWidth: root.showSidePlaylist ? splitPlayerWidth : Math.max(0, width)
            readonly property real playlistPaneWidth: root.showOverlayPlaylist ? Math.max(0, width) : Math.max(0, splitSpace - splitPlayerWidth)

            function resizeSplit(newWidth) {
                if (!root.showSidePlaylist || splitSpace <= 0) return
                root.splitRatio = Math.max(minPlayerWidth, Math.min(maxPlayerWidth, newWidth)) / splitSpace
            }

            // LEFT COLUMN: Main Player (Metadata + Waveform + Modern Transport & Volume)
            Item {
                id: playerColumn
                visible: !root.showOverlayPlaylist
                x: 0; y: 0
                width: splitHost.playerPaneWidth
                height: splitHost.height

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: splitHost.pad
                    anchors.topMargin: splitHost.pad
                    anchors.bottomMargin: splitHost.pad
                    anchors.rightMargin: root.showSidePlaylist ? 0 : splitHost.pad
                    spacing: root.compactHeight ? 4 : 6

                // Track info row (Artwork/Disc + Title + Artist + Format badge + Playlist toggle)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        id: discBox
                        readonly property int sz: root.compactHeight ? 38 : (root.height >= 240 ? 60 : 50)
                        Layout.preferredWidth: sz
                        Layout.preferredHeight: sz
                        radius: 8
                        color: root.theme.surface
                        border.width: 1
                        border.color: root.isPlaying ? root.theme.accent : root.theme.border
                        clip: true

                        Design.EdgeRoundedClip {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: Math.max(0, discBox.radius - 1)
                            Image {
                                id: coverArtImage
                                anchors.fill: parent
                                source: root.currentCoverUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                cache: true
                                sourceSize: Qt.size(256, 256)
                                visible: status === Image.Ready
                            }
                        }

                        Canvas {
                            id: discCanvas
                            anchors.fill: parent
                            visible: coverArtImage.status !== Image.Ready
                            property color acc: root.theme.accent
                            property color sec: root.theme.secondary
                            property color mut: root.theme.muted
                            property bool active: root.isPlaying
                            onAccChanged: requestPaint()
                            onActiveChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.save()
                                c.scale(width / 48, height / 48)
                                c.strokeStyle = active ? acc : mut
                                c.fillStyle = active ? acc : mut
                                c.lineWidth = 2.2
                                c.lineCap = "round"
                                c.lineJoin = "round"
                                // Minimalist music note glyph
                                c.beginPath()
                                c.moveTo(20, 31); c.lineTo(20, 15); c.lineTo(33, 12); c.lineTo(33, 28)
                                c.stroke()
                                c.beginPath(); c.ellipse ? c.arc(16.5, 31.5, 3.8, 0, Math.PI * 2) : c.arc(16.5, 31.5, 3.8, 0, Math.PI * 2); c.fill()
                                c.beginPath(); c.arc(29.5, 28.5, 3.8, 0, Math.PI * 2); c.fill()
                                c.restore()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: root.displayTitle
                                color: root.theme.text
                                font.pixelSize: root.compactHeight ? 13 : 15
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            Rectangle {
                                visible: root.prefs.showFormatBadge && root.formatTag.length > 0
                                implicitWidth: fmtText.implicitWidth + 10
                                implicitHeight: 18
                                radius: 9
                                color: root.currentTrack && root.currentTrack.lossless
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                    : root.theme.surface
                                border.width: 1
                                border.color: root.currentTrack && root.currentTrack.lossless ? root.theme.accent : root.theme.border
                                Text {
                                    id: fmtText
                                    anchors.centerIn: parent
                                    text: root.formatTag
                                    color: root.currentTrack && root.currentTrack.lossless ? root.theme.accent : root.theme.muted
                                    font.pixelSize: 10
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                            }
                            MediaCtrlBtn {
                                id: nowPlayingFavBtn
                                variant: "ghost"
                                btnSize: 26
                                activeState: root.currentTrackIsFavorite
                                enabled: !root.preview && !!(root.currentTrack && root.currentTrack.path)
                                Accessible.name: root.currentTrackIsFavorite ? "Retirer des Favoris" : "Ajouter aux Favoris"
                                onClicked: if (root.currentTrack && root.currentTrack.path) root.toggleFavoriteTrack(root.currentTrack.path)
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent
                                        width: 15; height: 15
                                        name: root.currentTrackIsFavorite ? "heartFilled" : "heart"
                                        ink: root.currentTrackIsFavorite ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                            MediaCtrlBtn {
                                variant: "ghost"
                                btnSize: 26
                                activeState: root.showSidePlaylist || root.showOverlayPlaylist
                                enabled: !root.preview
                                Accessible.name: "Afficher ou masquer la playlist"
                                onClicked: {
                                    if (root.wideLayout) {
                                        const current = root.userToggledPlaylist ? root.playlistOpen : root.prefs.showPlaylist
                                        root.userToggledPlaylist = true
                                        root.playlistOpen = !current
                                    } else {
                                        root.userToggledPlaylist = true
                                        root.playlistOpen = !root.playlistOpen
                                    }
                                }
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent
                                        width: 15; height: 15
                                        name: "playlist"
                                        ink: (root.showSidePlaylist || root.showOverlayPlaylist) ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.statusMessage.length > 0 ? root.statusMessage : root.displayArtist
                            color: root.statusMessage.length > 0 ? "#ef7777" : root.theme.muted
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }
                }

                // Waveform + Scrubbing zone
                Rectangle {
                    id: waveContainer
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.compactHeight ? 34 : 48
                    radius: 8
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.55)
                    border.width: 1
                    border.color: root.scrubbing ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.65)
                    clip: true

                    Canvas {
                        id: waveCanvas
                        anchors.fill: parent
                        anchors.margins: 2
                        readonly property var renderBars: root.preview ? MusicLogic.demoWaveform(96) : root.waveformBars
                        readonly property real renderProg: root.progressRatio
                        readonly property string renderStyle: root.activeWaveformStyle
                        readonly property string renderMode: root.prefs.waveformMode
                        readonly property var renderTheme: root.theme
                        onRenderBarsChanged: requestPaint()
                        onRenderProgChanged: requestPaint()
                        onRenderStyleChanged: requestPaint()
                        onRenderModeChanged: requestPaint()
                        onRenderThemeChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onAvailableChanged: if (available) requestPaint()
                        onPaint: MusicLogic.drawWaveform(
                            getContext("2d"), width, height,
                            renderBars, renderProg, renderStyle, renderMode,
                            renderTheme, root.isPlaying, root.liveLevel, root.livePhase
                        )
                    }

                    Text {
                        visible: !root.preview && root.waveformLoading
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: 5
                        text: "Analyse…"
                        color: root.theme.muted
                        font.pixelSize: 10
                        textFormat: Text.PlainText
                    }

                    MouseArea {
                        id: scrubArea
                        anchors.fill: parent
                        enabled: !root.preview && root.durationMs > 0
                        preventStealing: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        function updateRatio(mx) {
                            root.scrubRatio = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                            waveCanvas.requestPaint()
                        }
                        onPressed: mouse => {
                            root.scrubbing = true
                            updateRatio(mouse.x)
                        }
                        onPositionChanged: mouse => {
                            if (root.scrubbing) updateRatio(mouse.x)
                        }
                        onReleased: mouse => {
                            if (!root.scrubbing) return
                            updateRatio(mouse.x)
                            const targetMs = MusicLogic.computeSeekPosition(mouse.x, width, root.durationMs)
                            root.scrubbing = false
                            if (root.engine) root.engine.seek(targetMs)
                            waveCanvas.requestPaint()
                        }
                        onCanceled: {
                            root.scrubbing = false
                            waveCanvas.requestPaint()
                        }
                    }

                    // Quick waveform style switcher pill in top-right corner
                    Rectangle {
                        id: waveStyleChip
                        visible: !root.preview && waveContainer.height >= 40
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 4
                        z: 3
                        implicitWidth: styleChipTxt.implicitWidth + 10
                        implicitHeight: 17
                        radius: 8
                        color: styleChipArea.containsMouse
                            ? Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.92)
                            : Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.62)
                        border.width: 1
                        border.color: styleChipArea.containsMouse ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.5)
                        Text {
                            id: styleChipTxt
                            anchors.centerIn: parent
                            text: MusicLogic.styleShortLabel(root.activeWaveformStyle)
                            color: styleChipArea.containsMouse ? root.theme.accent : root.theme.muted
                            font.pixelSize: 9
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            id: styleChipArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cycleWaveformStyleAction()
                        }
                    }
                }

                // Time row (elapsed / track counter / duration)
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: MusicLogic.formatTime(root.positionMs)
                        color: root.theme.muted
                        font.pixelSize: 10
                        textFormat: Text.PlainText
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: !root.preview && root.tracks.length > 0
                        text: (root.currentIndex >= 0 ? (root.currentIndex + 1) : 0) + " / " + root.tracks.length
                        color: root.theme.muted
                        font.pixelSize: 10
                        textFormat: Text.PlainText
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: MusicLogic.formatTime(root.durationMs)
                        color: root.theme.muted
                        font.pixelSize: 10
                        textFormat: Text.PlainText
                    }
                }

                // Subtle clickable "À suivre" indicator (Wave 3 item 12)
                RowLayout {
                    id: upNextRow
                    visible: !root.compactHeight && root.upNextText.length > 0
                    Layout.fillWidth: true
                    spacing: 5
                    IconGlyph {
                        width: 12; height: 12
                        name: "queue"
                        ink: (root.upNextInfo && root.upNextInfo.source === "queue") ? root.theme.accent : root.theme.muted
                        opacity: (root.upNextInfo && root.upNextInfo.source === "queue") ? 0.95 : 0.72
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.upNextText
                        color: (root.upNextInfo && root.upNextInfo.source === "queue") ? root.theme.accent : root.theme.muted
                        font.pixelSize: 10
                        font.bold: !!(root.upNextInfo && root.upNextInfo.source === "queue")
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.preview
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!root.showSidePlaylist && !root.showOverlayPlaylist) {
                                    root.userToggledPlaylist = true
                                    root.playlistOpen = true
                                }
                                root.queuePanelOpen = !root.queuePanelOpen
                            }
                        }
                    }
                }

                // Unified modern media transport + volume bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.compactHeight ? 38 : 44
                    radius: height / 2
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.58)
                    border.width: 1
                    border.color: Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)

                    RowLayout {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 14, implicitWidth)
                        spacing: root.compactHeight ? 4 : 6

                        // Shuffle (ghost)
                        MediaCtrlBtn {
                            variant: "ghost"
                            btnSize: root.compactHeight ? 28 : 32
                            activeState: root.shuffle
                            enabled: !root.preview
                            Accessible.name: "Lecture aléatoire"
                            onClicked: root.toggleShuffle()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 16; height: 16
                                    name: "shuffle"
                                    ink: root.shuffle ? root.theme.accent : root.theme.muted
                                }
                            }
                        }

                        // Previous (subtle circular)
                        MediaCtrlBtn {
                            variant: "subtle"
                            btnSize: root.compactHeight ? 28 : 32
                            enabled: !root.preview && root.tracks.length > 0
                            Accessible.name: "Piste précédente"
                            onClicked: root.playPrevious()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 16; height: 16
                                    name: "prev"
                                    ink: root.theme.text
                                }
                            }
                        }

                        // Play / Pause (primary circular accent)
                        MediaCtrlBtn {
                            variant: "primary"
                            btnSize: root.compactHeight ? 32 : 38
                            enabled: !root.preview && root.tracks.length > 0
                            Accessible.name: root.isPlaying ? "Pause" : "Lecture"
                            onClicked: root.togglePlayPause()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: root.compactHeight ? 16 : 19
                                    height: width
                                    name: root.isPlaying ? "pause" : "play"
                                    ink: root.theme.black || "#070a10"
                                }
                            }
                        }

                        // Next (subtle circular)
                        MediaCtrlBtn {
                            variant: "subtle"
                            btnSize: root.compactHeight ? 28 : 32
                            enabled: !root.preview && root.tracks.length > 0
                            Accessible.name: "Piste suivante"
                            onClicked: root.playNext(false)
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 16; height: 16
                                    name: "next"
                                    ink: root.theme.text
                                }
                            }
                        }

                        // Repeat (ghost)
                        MediaCtrlBtn {
                            variant: "ghost"
                            btnSize: root.compactHeight ? 28 : 32
                            activeState: root.repeatMode !== "none"
                            enabled: !root.preview
                            Accessible.name: "Répétition"
                            onClicked: root.cycleRepeatMode()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 16; height: 16
                                    name: "repeat"
                                    ink: root.repeatMode !== "none" ? root.theme.accent : root.theme.muted
                                }
                                Text {
                                    visible: root.repeatMode === "one"
                                    anchors.centerIn: parent
                                    text: "1"
                                    color: root.theme.accent
                                    font.pixelSize: 8
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        // Subtle divider between transport and volume
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 16
                            color: root.theme.border
                            opacity: 0.45
                        }

                        // Mute toggle (grouped with playback controls)
                        MediaCtrlBtn {
                            variant: "ghost"
                            btnSize: root.compactHeight ? 26 : 30
                            activeState: root.muted
                            enabled: !root.preview
                            Accessible.name: root.muted ? "Réactiver le son" : "Couper le son"
                            onClicked: root.toggleMute()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 16; height: 16
                                    name: "volume"
                                    level: root.muted ? 0 : root.volumeLevel
                                    ink: root.muted ? "#ef7777" : root.theme.text
                                }
                            }
                        }

                        // Modern inline Volume slider (grouped right next to Mute & playback controls)
                        Item {
                            id: volSlider
                            Layout.preferredWidth: root.compactHeight ? 54 : 74
                            Layout.preferredHeight: 24
                            visible: playerColumn.width >= 240
                            readonly property real visualVol: root.muted ? 0 : root.volumeLevel
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 5
                                radius: 3
                                color: Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * volSlider.visualVol
                                    radius: 3
                                    color: root.muted ? root.theme.muted : root.theme.accent
                                }
                            }
                            Rectangle {
                                width: volMouse.containsMouse || volMouse.pressed ? 13 : 10
                                height: width
                                radius: width / 2
                                y: (parent.height - height) / 2
                                x: Math.max(0, Math.min(parent.width - width, volSlider.visualVol * parent.width - width / 2))
                                color: root.theme.text
                                border.width: 1.5
                                border.color: root.muted ? root.theme.muted : root.theme.accent
                                Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                id: volMouse
                                anchors.fill: parent
                                enabled: !root.preview
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: Qt.PointingHandCursor
                                function apply(mx) { root.setVolume(mx / Math.max(1, width)) }
                                onPressed: mouse => apply(mouse.x)
                                onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
                            }
                        }
                    }
                }
                }
            }

            // ADJUSTABLE SEPARATOR — identical design & feel to Twitch FavoritesPage divider
            Item {
                id: divider
                x: playerColumn.width
                y: 0
                width: splitHost.dividerWidth
                height: splitHost.height
                visible: root.showSidePlaylist
                enabled: root.showSidePlaylist && !root.preview
                z: 5

                Rectangle {
                    anchors.centerIn: parent
                    width: splitDrag.pressed ? 3 : 1
                    height: parent.height
                    color: splitDrag.pressed ? root.theme.accent : root.theme.border
                    opacity: splitDrag.pressed ? 1 : 0.6
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 10
                    height: Math.min(44, Math.max(24, parent.height - 16))
                    radius: 5
                    color: splitDrag.pressed ? root.theme.accent : root.theme.border
                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: 3
                            Rectangle {
                                width: 4; height: 4; radius: 2
                                color: splitDrag.pressed ? root.theme.bg : root.theme.text
                            }
                        }
                    }
                }
                MouseArea {
                    id: splitDrag
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    preventStealing: true
                    cursorShape: Qt.SplitHCursor
                    property real grabOffset: 0
                    onPressed: mouse => {
                        grabOffset = mapToItem(splitHost, mouse.x, mouse.y).x - splitHost.playerPaneWidth
                    }
                    onPositionChanged: mouse => {
                        if (pressed)
                            splitHost.resizeSplit(mapToItem(splitHost, mouse.x, mouse.y).x - grabOffset)
                    }
                    onReleased: {
                        const rounded = Math.round(root.splitRatio * 1000) / 1000
                        root.settingRequested("splitRatio", rounded)
                    }
                    onDoubleClicked: {
                        root.splitRatio = 0.56
                        root.settingRequested("splitRatio", 0.56)
                    }
                }
            }

            // RIGHT COLUMN (full-height flush column, no rounding, +10% scaled playlist items)
            Rectangle {
                id: playlistPane
                visible: root.showSidePlaylist || root.showOverlayPlaylist
                x: root.showOverlayPlaylist ? 0 : (divider.x + divider.width)
                y: 0
                width: splitHost.playlistPaneWidth
                height: splitHost.height
                radius: 0
                color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.55)
                border.width: 0
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 6

                    // Minimalist playlist header: top-down swipe hint pill + active playlist title
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        // Subtle pull-down handle bar (matches Twitch top-drawer affordance)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            Rectangle {
                                anchors.centerIn: parent
                                width: 32; height: 3; radius: 2
                                color: playlistDrawerItem.opened ? root.theme.accent : root.theme.muted
                                opacity: playlistDrawerItem.opened ? 0.9 : 0.42
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.preview
                                cursorShape: Qt.PointingHandCursor
                                onClicked: playlistDrawerItem.opened = !playlistDrawerItem.opened
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            PlayerBtn {
                                visible: root.showOverlayPlaylist
                                btnSize: 27
                                tip: "Retour au lecteur"
                                onClicked: root.playlistOpen = false
                                contentItem: Item {
                                    IconGlyph { anchors.centerIn: parent; width: 16; height: 16; name: "back"; ink: root.theme.text }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.preview
                                    ? "PLAYLISTS · 4"
                                    : ((root.currentPlaylistName || "PLAYLIST").toUpperCase() + " · " + MusicLogic.formatPlaylistMeta(root.tracks.length, root.currentPlaylistDuration, ""))
                                color: root.theme.accent
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: playlistDrawerItem.opened = !playlistDrawerItem.opened
                                }
                            }

                            // View mode switcher pill: Pistes <-> Albums <-> Dossiers (Wave 4 item 7)
                            Rectangle {
                                id: viewModePill
                                visible: !root.addingTracksMode && (root.preview || root.tracks.length > 0)
                                Layout.preferredHeight: 24
                                implicitWidth: viewPillRow.implicitWidth + 10
                                radius: 12
                                color: root.viewMode !== "tracks"
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                    : (viewPillArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : "transparent")
                                border.width: 1
                                border.color: root.viewMode !== "tracks"
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)
                                RowLayout {
                                    id: viewPillRow
                                    anchors.centerIn: parent
                                    spacing: 3
                                    IconGlyph {
                                        width: 12; height: 12
                                        name: root.viewMode === "albums" ? "grid" : (root.viewMode === "folders" ? "folder" : "playlist")
                                        ink: root.viewMode !== "tracks" ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        text: MusicLogic.viewModeShortLabel(root.viewMode)
                                        color: root.viewMode !== "tracks" ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 10
                                        font.bold: root.viewMode !== "tracks"
                                        textFormat: Text.PlainText
                                    }
                                }
                                MouseArea {
                                    id: viewPillArea
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) root.setViewModeAction("tracks")
                                        else root.cycleViewModeAction()
                                    }
                                }
                            }

                            // Play Queue ("À suivre") toggle button with live counter badge
                            Rectangle {
                                id: queueToggleBtn
                                visible: !root.preview && !root.addingTracksMode
                                Layout.preferredHeight: 24
                                implicitWidth: queueBtnRow.implicitWidth + 10
                                radius: 12
                                color: (root.queuePanelOpen || root.playQueue.length > 0)
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, root.queuePanelOpen ? 0.24 : 0.14)
                                    : (queueBtnArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : "transparent")
                                border.width: 1
                                border.color: (root.queuePanelOpen || root.playQueue.length > 0)
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)
                                RowLayout {
                                    id: queueBtnRow
                                    anchors.centerIn: parent
                                    spacing: 3
                                    IconGlyph {
                                        width: 12; height: 12
                                        name: "queue"
                                        ink: (root.queuePanelOpen || root.playQueue.length > 0) ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        visible: root.playQueue.length > 0
                                        text: String(root.playQueue.length)
                                        color: root.theme.accent
                                        font.pixelSize: 10
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                }
                                MouseArea {
                                    id: queueBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.targetPickerOpen = false
                                        root.queuePanelOpen = !root.queuePanelOpen
                                    }
                                }
                            }

                            // Reversible quick sort pill (never alters saved drag-and-drop order)
                            Rectangle {
                                id: sortModePill
                                visible: !root.addingTracksMode && root.viewMode === "tracks" && (root.preview || root.tracks.length > 1)
                                Layout.preferredHeight: 24
                                implicitWidth: sortPillRow.implicitWidth + 12
                                radius: 12
                                color: root.sortMode !== "custom"
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                    : (sortPillArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : "transparent")
                                border.width: 1
                                border.color: root.sortMode !== "custom"
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)
                                RowLayout {
                                    id: sortPillRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    IconGlyph {
                                        width: 12; height: 12
                                        name: "sort"
                                        ink: root.sortMode !== "custom" ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        text: MusicLogic.sortModeShortLabel(root.sortMode)
                                        color: root.sortMode !== "custom" ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 10
                                        font.bold: root.sortMode !== "custom"
                                        textFormat: Text.PlainText
                                    }
                                }
                                MouseArea {
                                    id: sortPillArea
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) root.resetSortModeAction()
                                        else root.cycleSortModeAction()
                                    }
                                }
                            }

                            PlayerBtn {
                                btnSize: 27
                                enabled: !root.preview
                                activeState: playlistDrawerItem.opened
                                tip: "Ouvrir le tiroir des playlists (glisser vers le bas)"
                                onClicked: playlistDrawerItem.opened = !playlistDrawerItem.opened
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent; width: 15; height: 15
                                        name: playlistDrawerItem.opened ? "up" : "down"
                                        ink: playlistDrawerItem.opened ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                        }
                    }

                    // Transient non-intrusive feedback banner (favorites, duplicates, batch add, export)
                    Rectangle {
                        id: feedbackBanner
                        visible: !root.preview && root.feedbackMessage.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: 4
                        color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.5)
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            text: root.feedbackMessage
                            color: root.theme.accent
                            font.pixelSize: 10
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }

                    // Built-in Deck track picker bar (+10%)
                    ColumnLayout {
                        id: builtInPickerBar
                        visible: !root.preview && root.addingTracksMode && root.currentPlaylistEditable
                        Layout.fillWidth: true
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Text {
                                Layout.fillWidth: true
                                text: "Ajouter depuis le dossier (" + root.filteredLibraryTracks.length + ")"
                                color: root.theme.accent
                                font.pixelSize: 11
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            PlayerBtn {
                                visible: root.filteredLibraryTracks.length > 0
                                btnSize: 25
                                activeState: true
                                caption: "+ Tout (" + root.filteredLibraryTracks.length + ")"
                                tip: "Ajouter toutes les pistes affichées (anti-doublon)"
                                onClicked: root.addTracksToPlaylist(root.currentPlaylistId, root.filteredLibraryTracks.map(t => t.path))
                            }
                            PlayerBtn {
                                btnSize: 25
                                caption: "Fichiers…"
                                tip: "Parcourir des fichiers audio sur le disque"
                                onClicked: root.openAddFilesPicker()
                            }
                            PlayerBtn {
                                btnSize: 25
                                primary: true
                                caption: "Terminé"
                                onClicked: root.addingTracksMode = false
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 27
                            radius: 4
                            color: root.theme.panel
                            border.width: 1
                            border.color: addSearchInput.activeFocus ? root.theme.accent : root.theme.border
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7; anchors.rightMargin: 5
                                spacing: 4
                                TextInput {
                                    id: addSearchInput
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.theme.text
                                    font.pixelSize: 12
                                    clip: true
                                    maximumLength: 80
                                    text: root.addSearchQuery
                                    onTextChanged: root.addSearchQuery = text
                                    Keys.onEscapePressed: { text = ""; focus = false }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Chercher un titre à ajouter…"
                                        color: root.theme.muted
                                        font.pixelSize: 11
                                        visible: !addSearchInput.text
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                                Text {
                                    visible: root.addSearchQuery.length > 0
                                    text: "×"
                                    color: root.theme.muted
                                    font.pixelSize: 13
                                    font.bold: true
                                    textFormat: Text.PlainText
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { addSearchInput.text = ""; root.addSearchQuery = "" }
                                    }
                                }
                            }
                        }
                    }

                    // Quick track filter + batch "+ Tout" button (shown when playlist has more than 3 tracks) (+10%)
                    RowLayout {
                        visible: !root.preview && !root.addingTracksMode && root.tracks.length > 3 && !root.compactHeight
                        Layout.fillWidth: true
                        spacing: 5
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 27
                            radius: 4
                            color: root.theme.panel
                            border.width: 1
                            border.color: trackFilterInput.activeFocus ? root.theme.accent : root.theme.border
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7; anchors.rightMargin: 5
                                spacing: 4
                                TextInput {
                                    id: trackFilterInput
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.theme.text
                                    font.pixelSize: 12
                                    clip: true
                                    maximumLength: 80
                                    text: root.searchQuery
                                    onTextChanged: root.searchQuery = text
                                    Keys.onEscapePressed: { text = ""; focus = false }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Filtrer les pistes (titre, artiste, FLAC…)"
                                        color: root.theme.muted
                                        font.pixelSize: 11
                                        visible: !trackFilterInput.text
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                                Text {
                                    visible: root.searchQuery.length > 0
                                    text: "×"
                                    color: root.theme.muted
                                    font.pixelSize: 13
                                    font.bold: true
                                    textFormat: Text.PlainText
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { trackFilterInput.text = ""; root.searchQuery = "" }
                                    }
                                }
                            }
                        }
                        PlayerBtn {
                            id: batchAddFilteredBtn
                            visible: root.searchQuery.length > 0 && root.filteredTracks.length > 0
                            btnSize: 27
                            activeState: true
                            caption: "+ Tout (" + root.filteredTracks.length + ")"
                            tip: "Ajouter toutes les pistes filtrées dans une playlist"
                            onClicked: root.requestAddTracks(
                                root.filteredTracks.map(t => t.path),
                                root.filteredTracks.length + " piste" + (root.filteredTracks.length > 1 ? "s" : "") + " filtrée" + (root.filteredTracks.length > 1 ? "s" : "")
                            )
                        }
                    }

                    // Tracks list with subtle auto-hiding scrollbar, reserved gutter and drag-and-drop reorder (+10%)
                    Item {
                        id: trackListContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Timer {
                            id: dragAutoScroll
                            interval: 30
                            repeat: true
                            running: root.trackDragActive && trackList.contentHeight > trackList.height
                            onTriggered: {
                                const edge = 30
                                const maxY = Math.max(0, trackList.contentHeight - trackList.height)
                                if (root.dragPointerY < edge && trackList.contentY > 0) {
                                    trackList.contentY = Math.max(0, trackList.contentY - 6)
                                } else if (root.dragPointerY > trackList.height - edge && trackList.contentY < maxY) {
                                    trackList.contentY = Math.min(maxY, trackList.contentY + 6)
                                }
                                root.dragTrackTo = MusicLogic.dropIndexForY(trackList.contentY + root.dragPointerY, 39, root.tracks.length)
                            }
                        }

                        ListView {
                            id: trackList
                            visible: root.addingTracksMode || root.viewMode === "tracks"
                            anchors.fill: parent
                            clip: true
                            spacing: 3
                            interactive: !root.trackDragActive
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.addingTracksMode ? root.filteredLibraryTracks : root.filteredTracks
                            property bool barEngaged: false
                            Timer {
                                id: trackBarHide
                                interval: 450
                                repeat: false
                                onTriggered: trackList.barEngaged = false
                            }
                            onContentYChanged: {
                                if (contentHeight > height + 1) {
                                    barEngaged = true
                                    trackBarHide.restart()
                                }
                            }
                            ScrollBar.vertical: ScrollBar {
                                id: trackVBar
                                readonly property bool canScroll: size > 0 && size < 0.999
                                readonly property bool reveal: canScroll && (active || hovered || pressed || trackList.barEngaged)
                                visible: canScroll
                                width: 5
                                padding: 0
                                policy: ScrollBar.AsNeeded
                                minimumSize: 0.14
                                contentItem: Rectangle {
                                    implicitWidth: 4
                                    implicitHeight: 24
                                    radius: 2
                                    color: trackVBar.pressed ? root.theme.accent : root.theme.muted
                                    opacity: !trackVBar.reveal ? 0 : trackVBar.pressed ? 0.68 : trackVBar.hovered ? 0.48 : 0.30
                                    Behavior on opacity { NumberAnimation { duration: trackVBar.reveal ? 110 : 240; easing.type: Easing.OutCubic } }
                                }
                                background: Item {}
                            }
                            delegate: Rectangle {
                                id: row
                                required property int index
                                required property var modelData
                                readonly property int origIdx: modelData.originalIndex !== undefined ? modelData.originalIndex : index
                                readonly property bool isCurrent: root.preview ? (index === 0) : (!root.addingTracksMode && origIdx === root.currentIndex)
                                readonly property bool isDragSource: root.trackDragActive && root.dragTrackFrom === row.origIdx
                                readonly property bool alreadyInPlaylist: root.addingTracksMode && !!(modelData && modelData.path && root.currentTrackPathsSet[modelData.path])
                                readonly property bool isFavorite: !root.preview && MusicLogic.isFavoriteTrack(root.favoritesMap, modelData)
                                width: Math.max(0, trackList.width - 9)
                                height: 36
                                radius: 5
                                opacity: isDragSource ? 0.35 : 1.0
                                color: isCurrent
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                    : rowMouse.containsMouse ? Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.9) : root.theme.panel
                                border.width: 1
                                border.color: isDragSource ? root.theme.accent : isCurrent ? root.theme.accent : "transparent"

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            if (!root.addingTracksMode && row.modelData && row.modelData.path)
                                                root.openTrackMenu(row.modelData, row.origIdx)
                                            return
                                        }
                                        if (root.addingTracksMode) {
                                            if (row.modelData && row.modelData.path)
                                                root.addSingleTrackToPlaylist(root.currentPlaylistId, row.modelData.path)
                                        } else {
                                            root.playIndex(row.origIdx, true)
                                        }
                                    }
                                    onPressAndHold: {
                                        if (!root.addingTracksMode && row.modelData && row.modelData.path)
                                            root.openTrackMenu(row.modelData, row.origIdx)
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 7
                                    spacing: 6

                                    Rectangle {
                                        id: rowThumbBox
                                        visible: !root.preview && !!(row.modelData.coverUrl) && rowThumbImg.status === Image.Ready
                                        Layout.preferredWidth: 25
                                        Layout.preferredHeight: 25
                                        radius: 4
                                        color: root.theme.surface
                                        border.width: row.isCurrent ? 1 : 0
                                        border.color: root.theme.accent
                                        clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent
                                            radius: 4
                                            Image {
                                                id: rowThumbImg
                                                anchors.fill: parent
                                                source: !root.preview && row.modelData.coverUrl ? row.modelData.coverUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                smooth: true
                                                cache: true
                                                sourceSize: Qt.size(64, 64)
                                            }
                                        }
                                    }

                                    Item {
                                        visible: !rowThumbBox.visible
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        IconGlyph {
                                            visible: row.isCurrent
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            name: root.isPlaying ? "eq" : "play"
                                            ink: root.theme.accent
                                        }
                                        Text {
                                            visible: !row.isCurrent
                                            anchors.centerIn: parent
                                            text: String(row.origIdx + 1)
                                            color: root.theme.muted
                                            font.pixelSize: 11
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Text {
                                            Layout.fillWidth: true
                                            text: row.modelData.title || row.modelData.fileName || "Piste"
                                            color: row.isCurrent ? root.theme.accent : root.theme.text
                                            font.pixelSize: 12
                                            font.bold: row.isCurrent
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            visible: !!(row.modelData.artist)
                                            Layout.fillWidth: true
                                            text: row.modelData.artist || ""
                                            color: root.theme.muted
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    Text {
                                        visible: (row.modelData.playCount || 0) > 0
                                        text: "×" + row.modelData.playCount
                                        color: root.theme.accent
                                        font.pixelSize: 10
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        visible: root.prefs.showFormatBadge && !!(row.modelData.format)
                                        text: row.modelData.format || ""
                                        color: row.modelData.lossless ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 10
                                        font.bold: !!row.modelData.lossless
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        visible: (row.modelData.duration || 0) > 0
                                        text: MusicLogic.formatTime((row.modelData.duration || 0) * 1000)
                                        color: root.theme.muted
                                        font.pixelSize: 11
                                        textFormat: Text.PlainText
                                    }

                                    // Built-in picker "+" / "✓" badge (+10%)
                                    Rectangle {
                                        visible: !root.preview && root.addingTracksMode
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 12
                                        color: row.alreadyInPlaylist
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.22)
                                            : "transparent"
                                        border.width: 1
                                        border.color: row.alreadyInPlaylist ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.6)
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            name: row.alreadyInPlaylist ? "check" : "plus"
                                            ink: row.alreadyInPlaylist ? root.theme.accent : root.theme.text
                                        }
                                    }

                                    // Queue button on track row: left-click = add to end of queue, right-click = play next
                                    Rectangle {
                                        visible: !root.preview && !root.addingTracksMode && !!(row.modelData && row.modelData.path)
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: 11
                                        color: queueRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                            : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 13; height: 13
                                            name: "queue"
                                            ink: queueRowArea.containsMouse ? root.theme.accent : root.theme.muted
                                            opacity: queueRowArea.containsMouse || rowMouse.containsMouse ? 0.9 : 0.42
                                        }
                                        MouseArea {
                                            id: queueRowArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => {
                                                if (!row.modelData || !row.modelData.path) return
                                                if (mouse.button === Qt.RightButton)
                                                    root.enqueueTrackNext(row.modelData)
                                                else
                                                    root.enqueueTrackLast(row.modelData)
                                            }
                                        }
                                    }

                                    // 1-tap Favorite heart toggle on track row
                                    Rectangle {
                                        visible: !root.preview && !root.addingTracksMode && !!(row.modelData && row.modelData.path)
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: 11
                                        color: favRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                            : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 13; height: 13
                                            name: row.isFavorite ? "heartFilled" : "heart"
                                            ink: row.isFavorite ? root.theme.accent : root.theme.muted
                                            opacity: row.isFavorite ? 1.0 : (favRowArea.containsMouse || rowMouse.containsMouse ? 0.85 : 0.38)
                                        }
                                        MouseArea {
                                            id: favRowArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (row.modelData && row.modelData.path)
                                                    root.toggleFavoriteTrack(row.modelData.path)
                                            }
                                        }
                                    }

                                    // Explicit playlist picker "+" button on track row
                                    Rectangle {
                                        visible: !root.preview && !root.addingTracksMode && !!(row.modelData && row.modelData.path)
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: 11
                                        color: quickAddArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.20)
                                            : "transparent"
                                        border.width: quickAddArea.containsMouse ? 1 : 0
                                        border.color: root.theme.accent
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            name: "plus"
                                            ink: quickAddArea.containsMouse ? root.theme.accent : root.theme.muted
                                        }
                                        MouseArea {
                                            id: quickAddArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (row.modelData && row.modelData.path) {
                                                    const lbl = row.modelData.title || row.modelData.fileName || "1 piste"
                                                    root.requestAddTracks([row.modelData.path], lbl)
                                                }
                                            }
                                        }
                                    }

                                    // Track context menu button "⋯" (Wave 4 item 9)
                                    Rectangle {
                                        visible: !root.preview && !root.addingTracksMode && !!(row.modelData && row.modelData.path)
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: 11
                                        color: moreRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                            : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            name: "more"
                                            ink: moreRowArea.containsMouse ? root.theme.accent : root.theme.muted
                                            opacity: moreRowArea.containsMouse || rowMouse.containsMouse ? 0.95 : 0.45
                                        }
                                        MouseArea {
                                            id: moreRowArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.openTrackMenu(row.modelData, row.origIdx)
                                        }
                                    }

                                    // Drag-and-drop reorder handle (+10%)
                                    Item {
                                        id: dragHandle
                                        visible: root.canReorderTracks
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 26
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 15; height: 15
                                            name: "grip"
                                            ink: dragHandleArea.pressed || dragHandleArea.containsMouse ? root.theme.accent : root.theme.muted
                                            opacity: dragHandleArea.pressed || dragHandleArea.containsMouse ? 0.95 : 0.48
                                        }
                                        MouseArea {
                                            id: dragHandleArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            preventStealing: true
                                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                            onPressed: mouse => {
                                                const pt = mapToItem(trackListContainer, mouse.x, mouse.y)
                                                root.dragTrackFrom = row.origIdx
                                                root.dragTrackTo = row.origIdx
                                                root.dragPointerY = pt.y
                                                root.dragTrackTitle = row.modelData.title || row.modelData.fileName || "Piste"
                                            }
                                            onPositionChanged: mouse => {
                                                if (!root.trackDragActive) return
                                                const pt = mapToItem(trackListContainer, mouse.x, mouse.y)
                                                root.dragPointerY = Math.max(0, Math.min(trackListContainer.height, pt.y))
                                                root.dragTrackTo = MusicLogic.dropIndexForY(trackList.contentY + root.dragPointerY, 39, root.tracks.length)
                                            }
                                            onReleased: {
                                                const from = root.dragTrackFrom
                                                const to = root.dragTrackTo
                                                root.dragTrackFrom = -1
                                                root.dragTrackTo = -1
                                                root.dragTrackTitle = ""
                                                if (from >= 0 && to >= 0 && from !== to)
                                                    root.commitTrackReorder(from, to)
                                            }
                                            onCanceled: {
                                                root.dragTrackFrom = -1
                                                root.dragTrackTo = -1
                                                root.dragTrackTitle = ""
                                            }
                                        }
                                    }

                                    // Remove button on managed .m3u8 playlists (+10%)
                                    Item {
                                        visible: !root.preview && !root.addingTracksMode && root.currentPlaylistEditable
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 22
                                        IconGlyph {
                                            anchors.centerIn: parent; width: 14; height: 14; name: "close"
                                            ink: removeTrackArea.containsMouse ? "#ef7777" : root.theme.muted
                                            opacity: removeTrackArea.containsMouse ? 1 : 0.65
                                        }
                                        MouseArea {
                                            id: removeTrackArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runMutation("remove", ["remove-track", root.currentPlaylistId, String(row.origIdx)])
                                        }
                                    }
                                }
                            }
                        }

                        // Insertion indicator bar during track drag-and-drop
                        Rectangle {
                            id: dropIndicator
                            visible: root.trackDragActive && root.dragTrackTo >= 0 && root.dragTrackTo !== root.dragTrackFrom
                            x: 2
                            width: Math.max(0, trackList.width - 13)
                            height: 2
                            radius: 1
                            z: 8
                            color: root.theme.accent
                            readonly property real targetY: {
                                const idx = root.dragTrackTo
                                const offset = root.dragTrackTo > root.dragTrackFrom ? 37 : -1
                                return idx * 39 + offset - trackList.contentY
                            }
                            y: Math.max(0, Math.min(trackListContainer.height - 2, targetY))
                            Rectangle { width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; x: -2; color: root.theme.accent }
                        }

                        // Floating ghost card following pointer during track drag (+10%)
                        Rectangle {
                            id: dragGhost
                            visible: root.trackDragActive
                            x: 2
                            width: Math.max(0, trackList.width - 13)
                            height: 34
                            y: Math.max(0, Math.min(trackListContainer.height - height, root.dragPointerY - height / 2))
                            z: 9
                            radius: 5
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.94)
                            border.width: 1.5
                            border.color: root.theme.accent
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                spacing: 6
                                IconGlyph { width: 14; height: 14; name: "grip"; ink: root.theme.accent }
                                Text {
                                    Layout.fillWidth: true
                                    text: root.dragTrackTitle
                                    color: root.theme.accent
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        // Albums / Folders cover-art GridView (Wave 4 item 7)
                        GridView {
                            id: albumFolderGrid
                            visible: !root.addingTracksMode && root.viewMode !== "tracks" && !root.activeGroup
                            anchors.fill: parent
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            readonly property int cols: Math.max(2, Math.floor((width - 8) / 112))
                            cellWidth: Math.max(96, Math.floor((width - 8) / cols))
                            cellHeight: cellWidth + 36
                            model: root.groupedCollections
                            ScrollBar.vertical: ScrollBar {
                                id: gridVBar
                                readonly property bool canScroll: size > 0 && size < 0.999
                                visible: canScroll
                                width: 5
                                padding: 0
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    implicitWidth: 4; implicitHeight: 24; radius: 2
                                    color: gridVBar.pressed ? root.theme.accent : root.theme.muted
                                    opacity: gridVBar.pressed ? 0.68 : 0.34
                                }
                                background: Item {}
                            }
                            delegate: Item {
                                id: gCell
                                required property var modelData
                                width: albumFolderGrid.cellWidth
                                height: albumFolderGrid.cellHeight

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 6
                                    color: gCardArea.containsMouse
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.14)
                                        : root.theme.panel
                                    border.width: 1
                                    border.color: gCardArea.containsMouse ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.6)

                                    MouseArea {
                                        id: gCardArea
                                        anchors.fill: parent
                                        enabled: !root.preview
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedGroupKey = gCell.modelData.key
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        spacing: 4

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 5
                                            color: root.theme.surface
                                            clip: true
                                            Design.EdgeRoundedClip {
                                                anchors.fill: parent
                                                radius: 5
                                                Image {
                                                    id: gCoverImg
                                                    anchors.fill: parent
                                                    source: !root.preview && gCell.modelData.coverUrl ? gCell.modelData.coverUrl : ""
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    smooth: true
                                                    cache: true
                                                    sourceSize: Qt.size(200, 200)
                                                    visible: status === Image.Ready
                                                }
                                            }
                                            IconGlyph {
                                                visible: gCoverImg.status !== Image.Ready
                                                anchors.centerIn: parent
                                                width: 28; height: 28
                                                name: root.viewMode === "folders" ? "folder" : "grid"
                                                ink: root.theme.accent
                                                opacity: 0.55
                                            }
                                            // HD lossless badge
                                            Rectangle {
                                                visible: !!gCell.modelData.allLossless
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 4
                                                implicitWidth: 24; implicitHeight: 15
                                                radius: 4
                                                color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.88)
                                                border.width: 1
                                                border.color: root.theme.accent
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "HD"
                                                    color: root.theme.accent
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                            // Quick hide-folder badge on hover in Folders view (never deletes local files)
                                            Rectangle {
                                                visible: !root.preview && root.viewMode === "folders" && gCardArea.containsMouse && !!(gCell.modelData.folderPath)
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.margins: 4
                                                width: 24; height: 24; radius: 12
                                                color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.90)
                                                border.width: 1
                                                border.color: hideFolderCardArea.containsMouse ? "#ef7777" : root.theme.border
                                                IconGlyph {
                                                    anchors.centerIn: parent
                                                    width: 13; height: 13
                                                    name: "eyeOff"
                                                    ink: hideFolderCardArea.containsMouse ? "#ef7777" : root.theme.muted
                                                }
                                                MouseArea {
                                                    id: hideFolderCardArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.excludeFolderAction(gCell.modelData.folderPath)
                                                }
                                            }
                                            // Quick-play circular badge on hover
                                            Rectangle {
                                                visible: !root.preview && gCardArea.containsMouse
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: 5
                                                width: 26; height: 26; radius: 13
                                                color: root.theme.accent
                                                IconGlyph {
                                                    anchors.centerIn: parent
                                                    width: 13; height: 13
                                                    name: "play"
                                                    ink: root.theme.black || "#070a10"
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.playGroupTracks(gCell.modelData.tracks)
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: gCell.modelData.title
                                            color: root.theme.text
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: (gCell.modelData.subtitle ? (gCell.modelData.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(gCell.modelData.count, gCell.modelData.totalDuration, "")
                                            color: root.theme.muted
                                            font.pixelSize: 9
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }
                        }

                        // Album / Folder detail view when a group card is opened (Wave 4 item 7)
                        ColumnLayout {
                            id: groupDetailView
                            visible: !root.addingTracksMode && root.viewMode !== "tracks" && !!root.activeGroup
                            anchors.fill: parent
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 54
                                radius: 6
                                color: root.theme.panel
                                border.width: 1
                                border.color: root.theme.border
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 7

                                    PlayerBtn {
                                        btnSize: 26
                                        tip: "Retour à la grille"
                                        onClicked: root.selectedGroupKey = ""
                                        contentItem: Item {
                                            IconGlyph { anchors.centerIn: parent; width: 14; height: 14; name: "back"; ink: root.theme.text }
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        radius: 5
                                        color: root.theme.surface
                                        clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent
                                            radius: 5
                                            Image {
                                                id: detailCoverImg
                                                anchors.fill: parent
                                                source: (!root.preview && root.activeGroup && root.activeGroup.coverUrl) ? root.activeGroup.coverUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                smooth: true
                                                cache: true
                                                sourceSize: Qt.size(96, 96)
                                                visible: status === Image.Ready
                                            }
                                        }
                                        IconGlyph {
                                            visible: detailCoverImg.status !== Image.Ready
                                            anchors.centerIn: parent
                                            width: 18; height: 18
                                            name: root.viewMode === "folders" ? "folder" : "grid"
                                            ink: root.theme.accent
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.activeGroup ? root.activeGroup.title : ""
                                            color: root.theme.text
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.activeGroup
                                                ? ((root.activeGroup.subtitle ? (root.activeGroup.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(root.activeGroup.count, root.activeGroup.totalDuration, ""))
                                                : ""
                                            color: root.theme.muted
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    PlayerBtn {
                                        btnSize: 26
                                        primary: true
                                        glyph: "play"; glyphSize: 13
                                        tip: "Lire tout l'album / dossier"
                                        onClicked: if (root.activeGroup) root.playGroupTracks(root.activeGroup.tracks)
                                    }
                                    PlayerBtn {
                                        btnSize: 26
                                        glyph: "queue"; glyphSize: 13; glyphColor: root.theme.accent
                                        tip: "Ajouter tout à la file « À suivre »"
                                        onClicked: if (root.activeGroup) root.enqueueGroupTracks(root.activeGroup.tracks)
                                    }
                                    PlayerBtn {
                                        btnSize: 26
                                        glyph: "addTracks"; glyphSize: 13; glyphColor: root.theme.text
                                        tip: "Ajouter tout à une playlist"
                                        onClicked: if (root.activeGroup) root.requestAddTracks(root.activeGroup.tracks.map(t => t.path), root.activeGroup.title)
                                    }
                                    PlayerBtn {
                                        id: hideGroupFolderBtn
                                        visible: !root.preview && !!(root.activeGroup && root.activeGroup.folderPath)
                                        btnSize: 26
                                        glyph: "eyeOff"; glyphSize: 13
                                        tip: "Masquer ce dossier de la bibliothèque (sans supprimer les fichiers)"
                                        onClicked: if (root.activeGroup && root.activeGroup.folderPath) root.excludeFolderAction(root.activeGroup.folderPath)
                                    }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 3
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.activeGroup ? root.activeGroup.tracks : []
                                delegate: Rectangle {
                                    id: gTrackRow
                                    required property int index
                                    required property var modelData
                                    readonly property int origIdx: modelData.originalIndex !== undefined ? modelData.originalIndex : index
                                    readonly property bool isCurrent: !root.preview && origIdx === root.currentIndex && !root.activeQueuedTrack
                                    readonly property bool isFavorite: !root.preview && MusicLogic.isFavoriteTrack(root.favoritesMap, modelData)
                                    width: Math.max(0, ListView.view.width - 6)
                                    height: 34
                                    radius: 5
                                    color: isCurrent
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                        : gTrackArea.containsMouse ? Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.9) : root.theme.panel
                                    border.width: 1
                                    border.color: isCurrent ? root.theme.accent : "transparent"

                                    MouseArea {
                                        id: gTrackArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.RightButton)
                                                root.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
                                            else
                                                root.playIndex(gTrackRow.origIdx, true)
                                        }
                                        onPressAndHold: root.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 6
                                        spacing: 6
                                        Text {
                                            Layout.preferredWidth: 18
                                            horizontalAlignment: Text.AlignHCenter
                                            text: (gTrackRow.modelData.trackNumber || 0) > 0 ? String(gTrackRow.modelData.trackNumber) : String(gTrackRow.index + 1)
                                            color: gTrackRow.isCurrent ? root.theme.accent : root.theme.muted
                                            font.pixelSize: 11
                                            font.bold: gTrackRow.isCurrent
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: gTrackRow.modelData.title || gTrackRow.modelData.fileName || "Piste"
                                            color: gTrackRow.isCurrent ? root.theme.accent : root.theme.text
                                            font.pixelSize: 12
                                            font.bold: gTrackRow.isCurrent
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            visible: (gTrackRow.modelData.duration || 0) > 0
                                            text: MusicLogic.formatTime((gTrackRow.modelData.duration || 0) * 1000)
                                            color: root.theme.muted
                                            font.pixelSize: 11
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                                            color: "transparent"
                                            IconGlyph {
                                                anchors.centerIn: parent; width: 13; height: 13
                                                name: gTrackRow.isFavorite ? "heartFilled" : "heart"
                                                ink: gTrackRow.isFavorite ? root.theme.accent : root.theme.muted
                                                opacity: gTrackRow.isFavorite ? 1.0 : 0.45
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (gTrackRow.modelData && gTrackRow.modelData.path) root.toggleFavoriteTrack(gTrackRow.modelData.path)
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                                            color: "transparent"
                                            IconGlyph { anchors.centerIn: parent; width: 14; height: 14; name: "more"; ink: root.theme.muted }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Per-track contextual action sheet ("⋯" / right-click / long-press — Wave 4 item 9)
                        Rectangle {
                            id: trackContextMenu
                            visible: !root.preview && !!root.contextTrack
                            anchors.fill: parent
                            z: 10
                            radius: 6
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.97)
                            border.width: 1
                            border.color: root.theme.accent
                            MouseArea { anchors.fill: parent }

                            readonly property bool ctxFav: MusicLogic.isFavoriteTrack(root.favoritesMap, root.contextTrack)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 5

                                // Track header + technical summary
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 7
                                    Rectangle {
                                        Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 5
                                        color: root.theme.surface; clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent; radius: 5
                                            Image {
                                                id: ctxCoverImg
                                                anchors.fill: parent
                                                source: (root.contextTrack && root.contextTrack.coverUrl) ? root.contextTrack.coverUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true; smooth: true; cache: true; sourceSize: Qt.size(72, 72)
                                                visible: status === Image.Ready
                                            }
                                        }
                                        IconGlyph {
                                            visible: ctxCoverImg.status !== Image.Ready
                                            anchors.centerIn: parent; width: 16; height: 16; name: "playlist"; ink: root.theme.accent
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.contextTrack ? (root.contextTrack.title || root.contextTrack.fileName || "Piste") : ""
                                            color: root.theme.text
                                            font.pixelSize: 12; font.bold: true
                                            elide: Text.ElideRight; textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.contextTrack
                                                ? ([root.contextTrack.artist || "", root.contextTrack.album || ""].filter(Boolean).join(" · ") || MusicLogic.folderBaseName(MusicLogic.parentFolderPath(root.contextTrack.path || "")))
                                                : ""
                                            color: root.theme.muted
                                            font.pixelSize: 10
                                            elide: Text.ElideRight; textFormat: Text.PlainText
                                        }
                                        Text {
                                            visible: text.length > 0
                                            Layout.fillWidth: true
                                            text: MusicLogic.trackTechnicalSummary(root.contextTrack)
                                            color: root.theme.accent
                                            font.pixelSize: 9; font.bold: true
                                            elide: Text.ElideRight; textFormat: Text.PlainText
                                        }
                                    }
                                    PlayerBtn {
                                        btnSize: 24
                                        tip: "Fermer"
                                        onClicked: root.closeTrackMenu()
                                        contentItem: Item {
                                            IconGlyph { anchors.centerIn: parent; width: 13; height: 13; name: "close"; ink: root.theme.muted }
                                        }
                                    }
                                }

                                // Scrollable touch action buttons
                                Flickable {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    contentWidth: width
                                    contentHeight: ctxActionsCol.implicitHeight
                                    boundsBehavior: Flickable.StopAtBounds

                                    ColumnLayout {
                                        id: ctxActionsCol
                                        width: parent.width
                                        spacing: 4

                                        component CtxActionRow: Rectangle {
                                            id: crow
                                            required property string iconName
                                            required property string label
                                            property bool danger: false
                                            property bool accentInk: false
                                            signal triggered()
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            radius: 5
                                            color: crowArea.containsMouse
                                                ? (danger ? Qt.rgba(0.94, 0.47, 0.47, 0.20) : Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16))
                                                : root.theme.surface
                                            border.width: 1
                                            border.color: crowArea.containsMouse ? (danger ? "#ef7777" : root.theme.accent) : root.theme.border
                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 9; anchors.rightMargin: 9
                                                spacing: 8
                                                IconGlyph {
                                                    width: 14; height: 14
                                                    name: crow.iconName
                                                    ink: crow.danger ? "#ef7777" : (crow.accentInk ? root.theme.accent : root.theme.text)
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: crow.label
                                                    color: crow.danger ? "#ef7777" : root.theme.text
                                                    font.pixelSize: 11
                                                    font.bold: crow.accentInk || crow.danger
                                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                                }
                                            }
                                            MouseArea {
                                                id: crowArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: crow.triggered()
                                            }
                                        }

                                        CtxActionRow {
                                            iconName: "play"; label: "Lire maintenant"; accentInk: true
                                            onTriggered: {
                                                const tr = root.contextTrack; const idx = root.contextTrackIndex
                                                root.closeTrackMenu()
                                                if (idx >= 0 && idx < root.tracks.length) root.playIndex(idx, true)
                                                else if (tr) root.playQueuedTrack(tr, true)
                                            }
                                        }
                                        CtxActionRow {
                                            iconName: "queue"; label: "Jouer juste après (tête de file)"
                                            onTriggered: { const tr = root.contextTrack; root.closeTrackMenu(); root.enqueueTrackNext(tr) }
                                        }
                                        CtxActionRow {
                                            iconName: "plus"; label: "Ajouter à la file « À suivre »"
                                            onTriggered: { const tr = root.contextTrack; root.closeTrackMenu(); root.enqueueTrackLast(tr) }
                                        }
                                        CtxActionRow {
                                            iconName: trackContextMenu.ctxFav ? "heartFilled" : "heart"
                                            label: trackContextMenu.ctxFav ? "Retirer des Favoris" : "Ajouter aux Favoris"
                                            accentInk: trackContextMenu.ctxFav
                                            onTriggered: { const tr = root.contextTrack; root.closeTrackMenu(); if (tr && tr.path) root.toggleFavoriteTrack(tr.path) }
                                        }
                                        CtxActionRow {
                                            iconName: "addTracks"; label: "Ajouter à une playlist…"
                                            onTriggered: {
                                                const tr = root.contextTrack
                                                root.closeTrackMenu()
                                                if (tr && tr.path) root.requestAddTracks([tr.path], tr.title || tr.fileName || "1 piste")
                                            }
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.album)
                                            iconName: "grid"; label: "Voir l’album « " + (root.contextTrack ? (root.contextTrack.album || "") : "") + " »"
                                            onTriggered: root.jumpToTrackGroup(root.contextTrack, "albums")
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.path)
                                            iconName: "folder"; label: "Voir le dossier"
                                            onTriggered: root.jumpToTrackGroup(root.contextTrack, "folders")
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.path && MusicLogic.parentFolderPath(root.contextTrack.path))
                                            iconName: "eyeOff"; label: "Masquer ce dossier (sans supprimer)"
                                            onTriggered: {
                                                const dir = MusicLogic.parentFolderPath(root.contextTrack.path)
                                                root.excludeFolderAction(dir)
                                            }
                                        }
                                        CtxActionRow {
                                            visible: root.currentPlaylistEditable && root.contextTrackIndex >= 0
                                            iconName: "trash"; label: "Retirer de cette playlist"; danger: true
                                            onTriggered: {
                                                const idx = root.contextTrackIndex
                                                root.closeTrackMenu()
                                                root.runMutation("remove", ["remove-track", root.currentPlaylistId, String(idx)])
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Play Queue ("À suivre") overlay panel over track list (Wave 3 item 1)
                        Rectangle {
                            id: queuePanel
                            visible: !root.preview && root.queuePanelOpen
                            anchors.fill: parent
                            z: 9
                            radius: 6
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.96)
                            border.width: 1
                            border.color: root.theme.accent
                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    IconGlyph { width: 14; height: 14; name: "queue"; ink: root.theme.accent }
                                    Text {
                                        Layout.fillWidth: true
                                        text: "FILE « À SUIVRE » · " + root.playQueue.length
                                        color: root.theme.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    PlayerBtn {
                                        visible: root.playQueue.length > 0
                                        btnSize: 24
                                        danger: true
                                        caption: "Vider"
                                        tip: "Vider la file d'attente"
                                        onClicked: root.clearQueue()
                                    }
                                    PlayerBtn {
                                        btnSize: 24
                                        glyph: "close"; glyphSize: 13
                                        tip: "Fermer la file"
                                        onClicked: root.queuePanelOpen = false
                                    }
                                }

                                ListView {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 4
                                    model: root.playQueue
                                    delegate: Rectangle {
                                        id: qRow
                                        required property int index
                                        required property var modelData
                                        width: ListView.view.width
                                        height: 36
                                        radius: 5
                                        color: qRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                            : root.theme.surface
                                        border.width: 1
                                        border.color: qRowArea.containsMouse ? root.theme.accent : root.theme.border
                                        MouseArea {
                                            id: qRowArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.playQueueAtIndex(qRow.index)
                                        }
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8; anchors.rightMargin: 6
                                            spacing: 5
                                            Text {
                                                text: String(qRow.index + 1)
                                                color: root.theme.accent
                                                font.pixelSize: 10
                                                font.bold: true
                                                textFormat: Text.PlainText
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: qRow.modelData.title || qRow.modelData.fileName || "Piste"
                                                    color: root.theme.text
                                                    font.pixelSize: 12
                                                    elide: Text.ElideRight
                                                    textFormat: Text.PlainText
                                                }
                                                Text {
                                                    visible: !!(qRow.modelData.artist)
                                                    Layout.fillWidth: true
                                                    text: qRow.modelData.artist || ""
                                                    color: root.theme.muted
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                            PlayerBtn {
                                                visible: qRow.index > 0
                                                btnSize: 22
                                                tip: "Monter dans la file"
                                                onClicked: root.moveQueueAt(qRow.index, qRow.index - 1)
                                                contentItem: Item {
                                                    IconGlyph { anchors.centerIn: parent; width: 12; height: 12; name: "up"; ink: root.theme.muted }
                                                }
                                            }
                                            PlayerBtn {
                                                visible: qRow.index + 1 < root.playQueue.length
                                                btnSize: 22
                                                tip: "Descendre dans la file"
                                                onClicked: root.moveQueueAt(qRow.index, qRow.index + 1)
                                                contentItem: Item {
                                                    IconGlyph { anchors.centerIn: parent; width: 12; height: 12; name: "down"; ink: root.theme.muted }
                                                }
                                            }
                                            PlayerBtn {
                                                btnSize: 22
                                                tip: "Retirer de la file"
                                                onClicked: root.removeQueueAt(qRow.index)
                                                contentItem: Item {
                                                    IconGlyph { anchors.centerIn: parent; width: 12; height: 12; name: "close"; ink: "#ef7777" }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: root.playQueue.length === 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    wrapMode: Text.Wrap
                                    color: root.theme.muted
                                    font.pixelSize: 11
                                    text: "File vide.\nClic sur l’icône file d’une piste pour l’ajouter à la suite (clic droit : jouer juste après)."
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        // Compact target-playlist picker overlay when adding to one of multiple playlists
                        Rectangle {
                            id: targetPlaylistPicker
                            visible: !root.preview && root.targetPickerOpen
                            anchors.fill: parent
                            z: 9
                            radius: 6
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.96)
                            border.width: 1
                            border.color: root.theme.accent
                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: "Ajouter « " + root.pendingAddLabel + " » à :"
                                        color: root.theme.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    PlayerBtn {
                                        btnSize: 24
                                        tip: "Annuler"
                                        onClicked: {
                                            root.targetPickerOpen = false
                                            root.pendingAddPaths = []
                                            root.pendingAddLabel = ""
                                        }
                                        contentItem: Item {
                                            IconGlyph { anchors.centerIn: parent; width: 13; height: 13; name: "close"; ink: root.theme.muted }
                                        }
                                    }
                                }

                                ListView {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 4
                                    model: root.managedPlaylists
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: ListView.view.width
                                        height: 34
                                        radius: 5
                                        color: targetChoiceArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                            : root.theme.surface
                                        border.width: 1
                                        border.color: targetChoiceArea.containsMouse ? root.theme.accent : root.theme.border
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8; anchors.rightMargin: 8
                                            spacing: 6
                                            IconGlyph {
                                                width: 14; height: 14
                                                name: modelData.isFavorites ? "heartFilled" : "playlist"
                                                ink: modelData.isFavorites ? root.theme.accent : root.theme.muted
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.name
                                                color: root.theme.text
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                            Text {
                                                text: MusicLogic.formatPlaylistMeta(modelData.count, modelData.totalDuration, "")
                                                color: root.theme.muted
                                                font.pixelSize: 10
                                                textFormat: Text.PlainText
                                            }
                                        }
                                        MouseArea {
                                            id: targetChoiceArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.addTracksToPlaylist(modelData.id, root.pendingAddPaths)
                                        }
                                    }
                                }

                                PlayerBtn {
                                    Layout.fillWidth: true
                                    btnSize: 28
                                    activeState: true
                                    caption: "+ Créer une nouvelle playlist"
                                    captionSize: 11
                                    onClicked: {
                                        root.targetPickerOpen = false
                                        playlistDrawerItem.opened = true
                                        root.creatingPlaylist = true
                                    }
                                }
                            }
                        }

                        Text {
                            visible: !root.preview && !root.targetPickerOpen && !root.queuePanelOpen && !root.contextTrack && (
                                root.addingTracksMode
                                    ? root.filteredLibraryTracks.length === 0
                                    : (root.viewMode === "tracks" ? root.filteredTracks.length === 0 : root.groupedCollections.length === 0)
                            )
                            anchors.centerIn: parent
                            width: parent.width - 16
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            color: root.theme.muted
                            font.pixelSize: 12
                            text: root.addingTracksMode
                                ? "Aucune piste disponible dans le dossier musical.\nClique sur « Fichiers… » ou configure un dossier dans Studio."
                                : root.currentPlaylistEditable
                                    ? "Playlist vide. Glisse vers le bas en haut de cette colonne pour ouvrir le tiroir des playlists et ajouter des musiques."
                                    : "Aucun fichier audio trouvé dans ce dossier.\nConfigure le chemin dans Studio (MP3, FLAC, WAV, OPUS, OGG, ALAC…)."
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            // TOP-DOWN PLAYLIST MANAGEMENT DRAWER (same gesture & feel as TwitchFavoriteDrawer over chat)
            Item {
                id: playlistDrawerItem
                anchors.fill: playlistPane
                z: 10
                property bool opened: false
                readonly property real edgeHeight: Math.min(36, height)
                property real distance: 0
                readonly property bool available: !root.preview && root.activePage && playlistPane.visible
                    && !(root.navigation && root.navigation.inOverview)
                visible: available
                enabled: available
                clip: true
                onOpenedChanged: if (!opened) {
                    root.confirmDeleteId = ""
                    root.renamingPlaylistId = ""
                    root.exportingPlaylistId = ""
                    root.creatingPlaylist = false
                }
                onAvailableChanged: if (!available) { opened = false; distance = 0 }
                Keys.onEscapePressed: event => { event.accepted = opened; opened = false }

                // Close passively when tapping/clicking outside the drawer
                Item {
                    parent: playlistDrawerItem.Window.window ? playlistDrawerItem.Window.window.contentItem : null
                    anchors.fill: parent
                    z: 10000
                    visible: playlistDrawerItem.opened && playlistDrawerItem.available
                    PointHandler {
                        onActiveChanged: if (active) {
                            const p = playlistDrawerItem.mapFromItem(parent, point.position.x, point.position.y)
                            if (p.x < 0 || p.y < 0 || p.x >= playlistDrawerItem.width || p.y >= playlistDrawerItem.height)
                                playlistDrawerItem.opened = false
                        }
                    }
                }

                // Top-edge downward drag trigger over the track list
                Item {
                    width: parent.width
                    height: playlistDrawerItem.edgeHeight
                    enabled: !playlistDrawerItem.opened
                    DragHandler {
                        id: playlistPull
                        target: null
                        xAxis.enabled: false
                        yAxis.minimum: 0
                        grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.ApprovesCancellation
                        onActiveTranslationChanged: {
                            if (active) playlistDrawerItem.distance = Math.max(0, Math.min(playlistDrawerItem.height, activeTranslation.y))
                        }
                        onCanceled: playlistDrawerItem.distance = 0
                        onActiveChanged: if (!active) {
                            if (playlistDrawerItem.available && playlistDrawerItem.distance >= Math.min(38, playlistDrawerItem.height / 4))
                                playlistDrawerItem.opened = true
                            playlistDrawerItem.distance = 0
                        }
                    }
                }

                // Sliding sheet containing all playlists and playlist management controls
                Item {
                    id: playlistSheet
                    objectName: "musicPlaylistSheet"
                    width: playlistDrawerItem.width
                    height: playlistDrawerItem.height
                    y: playlistDrawerItem.opened ? 0 : playlistDrawerItem.distance - height
                    Behavior on y {
                        enabled: !playlistPull.active && playlistDrawerItem.available
                        NumberAnimation { duration: 155; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 0
                        color: root.theme.panel
                        border.width: 1
                        border.color: root.theme.border
                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6
                            visible: playlistSheet.y > -playlistSheet.height
                            enabled: playlistDrawerItem.opened

                            // Drawer management toolbar
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    Layout.fillWidth: true
                                    text: "PLAYLISTS · " + root.playlists.length
                                    color: root.theme.accent
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }

                                PlayerBtn {
                                    btnSize: 26
                                    activeState: root.creatingPlaylist
                                    glyph: "plus"; glyphSize: 14
                                    glyphColor: root.creatingPlaylist ? root.theme.accent : root.theme.text
                                    tip: "Nouvelle playlist (.m3u8)"
                                    onClicked: {
                                        root.creatingPlaylist = !root.creatingPlaylist
                                        root.confirmDeleteId = ""
                                        if (root.creatingPlaylist) newPlaylistInput.forceActiveFocus()
                                    }
                                }

                                PlayerBtn {
                                    btnSize: 26
                                    glyph: "import"; glyphSize: 14
                                    tip: "Importer une playlist (.m3u / .pls / .xspf)"
                                    onClicked: root.openImportPlaylistPicker()
                                }

                                PlayerBtn {
                                    btnSize: 26
                                    glyph: "refresh"; glyphSize: 14
                                    tip: "Actualiser la bibliothèque"
                                    onClicked: root.refreshLibrary()
                                }

                                PlayerBtn {
                                    btnSize: 26
                                    glyph: "up"; glyphSize: 14
                                    glyphColor: root.theme.text
                                    tip: "Fermer le tiroir"
                                    onClicked: playlistDrawerItem.opened = false
                                }
                            }

                            // Inline new playlist form (.m3u8) inside drawer
                            RowLayout {
                                visible: root.creatingPlaylist
                                Layout.fillWidth: true
                                spacing: 5
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 4
                                    color: root.theme.surface
                                    border.width: 1
                                    border.color: newPlaylistInput.activeFocus ? root.theme.accent : root.theme.border
                                    TextInput {
                                        id: newPlaylistInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 7; anchors.rightMargin: 7
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: root.theme.text
                                        font.pixelSize: 12
                                        clip: true
                                        maximumLength: 80
                                        Keys.onReturnPressed: createPlBtn.clicked()
                                        Keys.onEscapePressed: { text = ""; root.creatingPlaylist = false }
                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Nom de la playlist (.m3u8)…"
                                            color: root.theme.muted
                                            font.pixelSize: 12
                                            visible: !newPlaylistInput.text
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                                PlayerBtn {
                                    id: createPlBtn
                                    btnSize: 28
                                    implicitWidth: 46
                                    primary: true
                                    caption: "OK"
                                    captionSize: 11
                                    tip: "Créer la playlist"
                                    onClicked: {
                                        const name = newPlaylistInput.text.trim()
                                        if (name.length > 0) {
                                            root.runMutation("create", ["create", name])
                                            newPlaylistInput.text = ""
                                            root.creatingPlaylist = false
                                        }
                                    }
                                }
                            }

                            // Scrollable playlists list inside drawer (+10%)
                            ListView {
                                id: drawerPlaylistList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 4
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.playlists
                                ScrollBar.vertical: ScrollBar {
                                    id: drawerPlVBar
                                    readonly property bool canScroll: size > 0 && size < 0.999
                                    visible: canScroll
                                    width: 5
                                    padding: 0
                                    policy: ScrollBar.AsNeeded
                                    contentItem: Rectangle {
                                        implicitWidth: 4; implicitHeight: 24; radius: 2
                                        color: drawerPlVBar.pressed ? root.theme.accent : root.theme.muted
                                        opacity: drawerPlVBar.pressed ? 0.68 : 0.34
                                    }
                                    background: Item {}
                                }
                                delegate: Rectangle {
                                    id: plItem
                                    required property var modelData
                                    readonly property bool active: modelData.id === root.currentPlaylistId
                                    readonly property bool isManaged: modelData.kind === "managed"
                                    readonly property bool isFavorites: !!modelData.isFavorites
                                    readonly property bool confirmingDelete: root.confirmDeleteId === modelData.id
                                    readonly property bool isRenaming: root.renamingPlaylistId === modelData.id
                                    readonly property bool isExporting: root.exportingPlaylistId === modelData.id
                                    width: Math.max(0, drawerPlaylistList.width - 9)
                                    height: 38
                                    radius: 5
                                    color: active
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                        : plItemMouse.containsMouse ? root.theme.surface : Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.52)
                                    border.width: 1
                                    border.color: (active || isRenaming || isExporting) ? root.theme.accent : "transparent"

                                    MouseArea {
                                        id: plItemMouse
                                        anchors.fill: parent
                                        enabled: !plItem.isRenaming && !plItem.isExporting
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.confirmDeleteId = ""
                                            root.renamingPlaylistId = ""
                                            root.exportingPlaylistId = ""
                                            root.addingTracksMode = false
                                            root.loadPlaylistById(plItem.modelData.id, false)
                                            root.activePlaylistSelected(plItem.modelData.id)
                                            playlistDrawerItem.opened = false
                                        }
                                    }

                                    // Inline rename mode
                                    RowLayout {
                                        visible: plItem.isRenaming
                                        anchors.fill: parent
                                        anchors.leftMargin: 7; anchors.rightMargin: 6
                                        spacing: 4

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 26
                                            radius: 4
                                            color: root.theme.panel
                                            border.width: 1
                                            border.color: root.theme.accent
                                            TextInput {
                                                id: renamePlInput
                                                anchors.fill: parent
                                                anchors.leftMargin: 6; anchors.rightMargin: 6
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: root.theme.text
                                                font.pixelSize: 12
                                                clip: true
                                                maximumLength: 80
                                                text: plItem.modelData.name
                                                Keys.onReturnPressed: root.commitRenamePlaylist(plItem.modelData.id, text)
                                                Keys.onEscapePressed: root.renamingPlaylistId = ""
                                                onVisibleChanged: if (visible) { text = plItem.modelData.name; forceActiveFocus(); selectAll() }
                                            }
                                        }

                                        PlayerBtn {
                                            btnSize: 25
                                            primary: true
                                            glyph: "check"; glyphSize: 13
                                            tip: "Valider le renommage"
                                            onClicked: root.commitRenamePlaylist(plItem.modelData.id, renamePlInput.text)
                                        }
                                        PlayerBtn {
                                            btnSize: 25
                                            glyph: "close"; glyphSize: 13
                                            tip: "Annuler"
                                            onClicked: root.renamingPlaylistId = ""
                                        }
                                    }

                                    // Inline export format selector (.m3u8 / .pls / .xspf)
                                    RowLayout {
                                        visible: !plItem.isRenaming && plItem.isExporting
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 6
                                        spacing: 4
                                        Text {
                                            Layout.fillWidth: true
                                            text: "Exporter « " + plItem.modelData.name + " » :"
                                            color: root.theme.accent
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Repeater {
                                            model: ["m3u8", "pls", "xspf"]
                                            delegate: PlayerBtn {
                                                required property string modelData
                                                btnSize: 24
                                                implicitWidth: 44
                                                activeState: true
                                                caption: "." + modelData
                                                captionSize: 10
                                                tip: "Exporter au format ." + modelData
                                                onClicked: root.openExportPlaylistPicker(plItem.modelData.id, plItem.modelData.name, modelData)
                                            }
                                        }
                                        PlayerBtn {
                                            btnSize: 24
                                            glyph: "close"; glyphSize: 13
                                            tip: "Annuler"
                                            onClicked: root.exportingPlaylistId = ""
                                        }
                                    }

                                    // Standard playlist card row
                                    RowLayout {
                                        visible: !plItem.isRenaming && !plItem.isExporting
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 6
                                        spacing: 4

                                        IconGlyph {
                                            width: 15; height: 15
                                            name: plItem.isFavorites
                                                ? "heartFilled"
                                                : (plItem.modelData.isSmart ? MusicLogic.smartPlaylistIcon(plItem.modelData.smartKind || "") : "playlist")
                                            ink: (plItem.active || plItem.isFavorites || plItem.modelData.isSmart) ? root.theme.accent : root.theme.muted
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            Text {
                                                Layout.fillWidth: true
                                                text: plItem.modelData.name
                                                color: plItem.active ? root.theme.accent : root.theme.text
                                                font.pixelSize: 12
                                                font.bold: plItem.active
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: MusicLogic.formatPlaylistMeta(plItem.modelData.count, plItem.modelData.totalDuration, plItem.modelData.format || "")
                                                color: root.theme.muted
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                        }

                                        // Add tracks directly to this custom playlist
                                        PlayerBtn {
                                            visible: plItem.isManaged && !plItem.confirmingDelete
                                            btnSize: 24
                                            glyph: "addTracks"; glyphSize: 13; glyphColor: root.theme.accent
                                            tip: "Ajouter des pistes à cette playlist"
                                            onClicked: root.openBuiltInTrackPickerFor(plItem.modelData.id)
                                        }

                                        // Rename inline (managed playlists other than Favoris)
                                        PlayerBtn {
                                            visible: plItem.isManaged && !plItem.isFavorites && !plItem.confirmingDelete
                                            btnSize: 24
                                            glyph: "edit"; glyphSize: 13
                                            tip: "Renommer la playlist"
                                            onClicked: {
                                                root.confirmDeleteId = ""
                                                root.exportingPlaylistId = ""
                                                root.renamingPlaylistId = plItem.modelData.id
                                            }
                                        }

                                        // Duplicate playlist (available on folder, external & managed playlists)
                                        PlayerBtn {
                                            visible: !plItem.confirmingDelete
                                            btnSize: 24
                                            glyph: "copy"; glyphSize: 13
                                            tip: "Dupliquer en playlist .m3u8"
                                            onClicked: root.duplicatePlaylistAction(plItem.modelData.id)
                                        }

                                        // Export playlist (.m3u8 / .pls / .xspf)
                                        PlayerBtn {
                                            visible: !plItem.confirmingDelete
                                            btnSize: 24
                                            glyph: "export"; glyphSize: 13
                                            tip: "Exporter (.m3u8, .pls, .xspf)"
                                            onClicked: {
                                                root.confirmDeleteId = ""
                                                root.renamingPlaylistId = ""
                                                root.exportingPlaylistId = plItem.modelData.id
                                            }
                                        }

                                        // Delete this custom playlist (clear 2-step pill confirmation, never touches audio files)
                                        PlayerBtn {
                                            visible: plItem.isManaged
                                            btnSize: 24
                                            implicitWidth: plItem.confirmingDelete ? 60 : 24
                                            danger: plItem.confirmingDelete
                                            glyph: plItem.confirmingDelete ? "" : "trash"
                                            glyphSize: 13
                                            caption: plItem.confirmingDelete ? "Suppr. ?" : ""
                                            captionSize: 10
                                            tip: plItem.confirmingDelete ? "Cliquer pour supprimer la playlist" : "Supprimer la playlist"
                                            onClicked: {
                                                if (plItem.confirmingDelete) {
                                                    root.deleteManagedPlaylist(plItem.modelData.id)
                                                } else {
                                                    root.renamingPlaylistId = ""
                                                    root.exportingPlaylistId = ""
                                                    root.confirmDeleteId = plItem.modelData.id
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Bottom close pull bar
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 36; height: 3; radius: 2
                                    color: root.theme.muted
                                    opacity: 0.45
                                }
                                DragHandler {
                                    target: null
                                    xAxis.enabled: false
                                    yAxis.maximum: 0
                                    onActiveChanged: if (!active && activeTranslation.y <= -18) playlistDrawerItem.opened = false
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: playlistDrawerItem.opened = false
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

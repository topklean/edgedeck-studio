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

    signal activePlaylistSelected(string playlistId)

    readonly property var prefs: JSON.parse(MusicLogic.preferences(preferencesJson))
    readonly property color accentCol: theme.accent
    readonly property color surfaceCol: theme.surface
    readonly property color panelCol: theme.panel
    readonly property color mutedCol: theme.muted
    readonly property string effectiveFolder: folderPath.length > 0 ? folderPath : defaultMusicDir
    readonly property string backendScript: Quickshell.shellDir + "/backend/music_library.py"

    // Layout responsiveness
    readonly property bool wideLayout: width >= 430
    readonly property bool compactHeight: height < 190
    property bool playlistOpen: true
    property bool userToggledPlaylist: false
    readonly property bool showSidePlaylist: wideLayout && (userToggledPlaylist ? playlistOpen : prefs.showPlaylist)
    readonly property bool showOverlayPlaylist: !wideLayout && playlistOpen && userToggledPlaylist

    // Playback & library state
    property var playlists: []
    property string currentPlaylistId: ""
    property string currentPlaylistName: ""
    property bool currentPlaylistEditable: false
    property var tracks: []
    property int currentIndex: -1
    property string searchQuery: ""
    property bool shuffle: prefs.shuffle
    property string repeatMode: prefs.repeatMode
    property var shuffleOrder: []
    property real volumeLevel: prefs.volume / 100.0
    property bool muted: false
    property string statusMessage: ""
    property bool libraryLoaded: false
    property int consecutiveErrors: 0

    // Waveform state
    property var waveformBars: MusicLogic.demoWaveform(96)
    property string waveformForPath: ""
    property bool waveformLoading: false
    property real livePhase: 0
    property bool scrubbing: false
    property real scrubRatio: 0

    // Inline playlist creation / deletion confirmation state
    property bool creatingPlaylist: false
    property string confirmDeleteId: ""

    // Sync initial preference defaults when not yet overridden in session
    property bool _prefsInitialized: false
    onPrefsChanged: {
        if (!_prefsInitialized) {
            shuffle = prefs.shuffle
            repeatMode = prefs.repeatMode
            volumeLevel = prefs.volume / 100.0
            if (prefs.activePlaylist && !currentPlaylistId) currentPlaylistId = prefs.activePlaylist
            _prefsInitialized = true
        }
        if (preview) waveCanvas.requestPaint()
    }

    readonly property var currentTrack: {
        if (preview) return MusicLogic.demoTracks()[0]
        if (currentIndex >= 0 && currentIndex < tracks.length) return tracks[currentIndex]
        return null
    }
    readonly property var filteredTracks: {
        if (preview) return MusicLogic.filterTracks(MusicLogic.demoTracks(), "")
        return MusicLogic.filterTracks(tracks, searchQuery)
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
        return engine ? engine.position : 0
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
        return currentPlaylistName || effectiveFolder || "Dossier musical"
    }
    readonly property string formatTag: {
        if (!currentTrack) return ""
        let t = currentTrack.format || ""
        if (currentTrack.bitDepth > 0 && currentTrack.sampleRate > 0)
            t += " · " + currentTrack.bitDepth + "b/" + Math.round(currentTrack.sampleRate / 1000) + "k"
        else if (currentTrack.lossless)
            t += " · LOSSLESS"
        return t
    }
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

    // Isolated QtMultimedia engine: never instantiated in Studio previews.
    Loader {
        id: engineLoader
        active: !root.preview && !!root.audioRouting
        onActiveChanged: syncEngine()
        Component.onCompleted: syncEngine()
        function syncEngine() {
            if (active) {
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
        stdout: SplitParser { onRead: line => listProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            try {
                const data = JSON.parse(listProc.buffer.trim() || "{}")
                if (data.ok && Array.isArray(data.playlists)) {
                    root.playlists = data.playlists
                    const preferred = root.currentPlaylistId || root.prefs.activePlaylist
                    const found = data.playlists.find(p => p.id === preferred)
                    const chosen = found ? found.id : (data.playlists.length > 0 ? data.playlists[0].id : "__folder__")
                    root.loadPlaylistById(chosen, false)
                } else {
                    root.statusMessage = "Impossible de lire la bibliothèque."
                }
            } catch (e) {
                root.statusMessage = "Erreur bibliothèque audio."
            }
        }
    }

    // Backend process: load playlist tracks
    Process {
        id: loadProc
        property string buffer: ""
        property bool autoPlayFirst: false
        stdout: SplitParser { onRead: line => loadProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            try {
                const data = JSON.parse(loadProc.buffer.trim() || "{}")
                if (data.ok && Array.isArray(data.tracks)) {
                    const prevPath = root.currentTrack ? root.currentTrack.path : ""
                    root.currentPlaylistId = data.playlistId || root.currentPlaylistId
                    root.currentPlaylistName = data.name || ""
                    root.currentPlaylistEditable = !!data.editable
                    root.tracks = data.tracks
                    root.statusMessage = ""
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
            } catch (e) {
                root.statusMessage = "Erreur chargement playlist."
            }
        }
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

    // Backend process: playlist mutations (create, delete, add-tracks, remove-track, move-track, import)
    Process {
        id: mutateProc
        property string buffer: ""
        property string actionKind: ""
        stdout: SplitParser { onRead: line => mutateProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => {
            try {
                const data = JSON.parse(mutateProc.buffer.trim() || "{}")
                if (data.ok) {
                    if (mutateProc.actionKind === "create" || mutateProc.actionKind === "import") {
                        if (data.playlistId) root.currentPlaylistId = data.playlistId
                        root.refreshLibrary()
                    } else if (mutateProc.actionKind === "delete") {
                        root.confirmDeleteId = ""
                        root.currentPlaylistId = "__folder__"
                        root.refreshLibrary()
                    } else {
                        root.loadPlaylistById(root.currentPlaylistId, false)
                        root.refreshPlaylistCounts()
                    }
                } else if (data.error) {
                    root.statusMessage = "Opération playlist : " + data.error
                }
            } catch (e) {}
        }
    }

    // Backend process: pick playlist or audio files from OS dialog
    Process {
        id: pickerProc
        property string buffer: ""
        property string mode: ""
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
                    root.runMutation("add", ["add-tracks", root.currentPlaylistId].concat(data.paths))
                }
            } catch (e) {}
        }
    }

    function refreshLibrary() {
        if (preview || listProc.running) return
        libraryLoaded = true
        listProc.command = ["python3", backendScript, "list", effectiveFolder]
        listProc.running = true
    }

    function refreshPlaylistCounts() {
        if (preview || listProc.running) return
        listProc.command = ["python3", backendScript, "list", effectiveFolder]
        listProc.running = true
    }

    function loadPlaylistById(plId, autoPlay) {
        if (preview || !plId) return
        if (loadProc.running) loadProc.running = false
        loadProc.autoPlayFirst = !!autoPlay
        loadProc.command = ["python3", backendScript, "load", plId, effectiveFolder]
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
        currentIndex = idx
        statusMessage = ""
        if (shuffle && shuffleOrder.length !== tracks.length) rebuildShuffle()
        requestWaveformFor(tr)
        if (engine) {
            engine.loadAndPlay(tr.url, startImmediately !== false)
        } else {
            statusMessage = "Moteur audio non initialisé."
        }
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
        if (preview || tracks.length === 0) return
        const nextIdx = MusicLogic.nextTrackIndex(currentIndex, tracks.length, repeatMode, shuffle, shuffleOrder, !!autoEnd)
        if (nextIdx >= 0) {
            if (autoEnd && repeatMode === "one" && engine) {
                engine.seek(0)
                engine.play()
            } else {
                playIndex(nextIdx, true)
            }
        } else if (engine) {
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
    }

    function toggleMute() {
        muted = !muted
        if (engine) engine.userMuted = muted
    }

    function toggleShuffle() {
        shuffle = !shuffle
        if (shuffle) rebuildShuffle()
    }

    function cycleRepeatMode() {
        repeatMode = MusicLogic.cycleRepeat(repeatMode)
    }

    Component.onCompleted: {
        if (!preview) refreshLibrary()
    }

    // Reusable tactile button in EdgeDeck style
    component PlayerBtn: Button {
        id: pbtn
        property bool activeState: false
        property bool primary: false
        property bool danger: false
        property int btnSize: 32
        implicitWidth: btnSize
        implicitHeight: btnSize
        padding: 0
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        background: Design.EdgeButtonFace {
            appearance: root.theme
            normalColor: pbtn.primary ? root.theme.accent : pbtn.activeState ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.22) : root.theme.surface
            filledColor: pbtn.primary ? root.theme.accent : root.theme.surface
            pressedColor: pbtn.primary ? Qt.darker(root.accentCol, 1.15) : Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.32)
            selectedColor: pbtn.primary ? root.theme.accent : Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.24)
            strokeColor: pbtn.danger ? "#ef7777" : (pbtn.activeState || pbtn.primary || pbtn.hovered) ? root.theme.accent : root.theme.border
            outlineColor: root.theme.border
            strokeWidth: 1
            pressed: pbtn.down
            selected: pbtn.activeState
            focused: pbtn.hovered
        }
    }

    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: root.border.width
        radius: Math.max(0, root.radius - root.border.width)

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.compactHeight ? 6 : 8
            spacing: 8

            // LEFT COLUMN: Main Player (Metadata + Waveform + Transport + Volume)
            ColumnLayout {
                id: playerColumn
                visible: !root.showOverlayPlaylist
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: root.showSidePlaylist ? 56 : 100
                spacing: root.compactHeight ? 4 : 6

                // Header bar: Widget title + Format badge + Playlist toggle
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: root.label || "LECTEUR MUSIQUE"
                        color: root.theme.accent
                        font.pixelSize: root.compactHeight ? 11 : 12
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Rectangle {
                        visible: root.prefs.showFormatBadge && root.formatTag.length > 0
                        implicitWidth: fmtText.implicitWidth + 10
                        implicitHeight: 18
                        radius: 4
                        color: root.currentTrack && root.currentTrack.lossless
                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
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

                    PlayerBtn {
                        btnSize: 24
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
                        contentItem: Canvas {
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.fillStyle = (root.showSidePlaylist || root.showOverlayPlaylist) ? root.theme.accent : root.theme.text
                                c.fillRect(5, 6, 14, 2)
                                c.fillRect(5, 11, 14, 2)
                                c.fillRect(5, 16, 10, 2)
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }
                }

                // Track info row (Artwork/Disc + Title + Artist)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        id: discBox
                        readonly property int sz: root.compactHeight ? 38 : (root.height >= 240 ? 60 : 50)
                        Layout.preferredWidth: sz
                        Layout.preferredHeight: sz
                        radius: 7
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
                                const cx = width / 2, cy = height / 2, r = Math.min(width, height) * 0.36
                                c.beginPath(); c.arc(cx, cy, r, 0, Math.PI * 2)
                                c.strokeStyle = active ? acc : mut; c.lineWidth = 2; c.stroke()
                                c.beginPath(); c.arc(cx, cy, r * 0.52, 0, Math.PI * 2)
                                c.strokeStyle = sec; c.globalAlpha = 0.55; c.lineWidth = 1.2; c.stroke()
                                c.globalAlpha = 1
                                c.beginPath(); c.arc(cx, cy, Math.max(2.5, r * 0.22), 0, Math.PI * 2)
                                c.fillStyle = active ? acc : mut; c.fill()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: root.displayTitle
                            color: root.theme.text
                            font.pixelSize: root.compactHeight ? 13 : 15
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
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
                    Layout.minimumHeight: root.compactHeight ? 32 : 44
                    radius: 6
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.72)
                    border.width: 1
                    border.color: root.scrubbing ? root.theme.accent : root.theme.border
                    clip: true

                    Canvas {
                        id: waveCanvas
                        anchors.fill: parent
                        anchors.margins: 2
                        readonly property var renderBars: root.preview ? MusicLogic.demoWaveform(96) : root.waveformBars
                        readonly property real renderProg: root.progressRatio
                        readonly property string renderStyle: root.prefs.waveformStyle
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
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 4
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
                }

                // Time row (elapsed / duration)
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

                // Transport controls + Volume bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    // Shuffle
                    PlayerBtn {
                        btnSize: root.compactHeight ? 28 : 32
                        activeState: root.shuffle
                        enabled: !root.preview
                        Accessible.name: "Lecture aléatoire"
                        onClicked: root.toggleShuffle()
                        contentItem: Canvas {
                            property color ink: root.shuffle ? root.theme.accent : root.theme.muted
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.save(); c.scale(width / 24, height / 24)
                                c.strokeStyle = ink; c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round"
                                c.beginPath(); c.moveTo(4, 7); c.lineTo(9, 7); c.lineTo(15, 17); c.lineTo(20, 17); c.stroke()
                                c.beginPath(); c.moveTo(4, 17); c.lineTo(9, 17); c.lineTo(15, 7); c.lineTo(20, 7); c.stroke()
                                c.beginPath(); c.moveTo(17, 4); c.lineTo(20, 7); c.lineTo(17, 10); c.stroke()
                                c.beginPath(); c.moveTo(17, 14); c.lineTo(20, 17); c.lineTo(17, 20); c.stroke()
                                c.restore()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    // Previous
                    PlayerBtn {
                        btnSize: root.compactHeight ? 28 : 32
                        enabled: !root.preview && root.tracks.length > 0
                        Accessible.name: "Piste précédente"
                        onClicked: root.playPrevious()
                        contentItem: Canvas {
                            property color ink: root.theme.text
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.save(); c.scale(width / 24, height / 24); c.fillStyle = ink
                                c.fillRect(5, 5, 2.5, 14)
                                c.beginPath(); c.moveTo(19, 5); c.lineTo(9, 12); c.lineTo(19, 19); c.closePath(); c.fill()
                                c.restore()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    // Play / Pause
                    PlayerBtn {
                        btnSize: root.compactHeight ? 32 : 36
                        primary: true
                        enabled: !root.preview && root.tracks.length > 0
                        Accessible.name: root.isPlaying ? "Pause" : "Lecture"
                        onClicked: root.togglePlayPause()
                        contentItem: Canvas {
                            property bool playing: root.isPlaying
                            property color ink: root.theme.black || "#070a10"
                            onPlayingChanged: requestPaint()
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.save(); c.scale(width / 24, height / 24); c.fillStyle = ink
                                if (playing) {
                                    c.fillRect(6, 5, 4.2, 14)
                                    c.fillRect(13.8, 5, 4.2, 14)
                                } else {
                                    c.beginPath(); c.moveTo(7, 4.5); c.lineTo(19.5, 12); c.lineTo(7, 19.5); c.closePath(); c.fill()
                                }
                                c.restore()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    // Next
                    PlayerBtn {
                        btnSize: root.compactHeight ? 28 : 32
                        enabled: !root.preview && root.tracks.length > 0
                        Accessible.name: "Piste suivante"
                        onClicked: root.playNext(false)
                        contentItem: Canvas {
                            property color ink: root.theme.text
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.save(); c.scale(width / 24, height / 24); c.fillStyle = ink
                                c.beginPath(); c.moveTo(5, 5); c.lineTo(15, 12); c.lineTo(5, 19); c.closePath(); c.fill()
                                c.fillRect(16.5, 5, 2.5, 14)
                                c.restore()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    // Repeat
                    PlayerBtn {
                        btnSize: root.compactHeight ? 28 : 32
                        activeState: root.repeatMode !== "none"
                        enabled: !root.preview
                        Accessible.name: "Répétition"
                        onClicked: root.cycleRepeatMode()
                        contentItem: Item {
                            Canvas {
                                anchors.fill: parent
                                property color ink: root.repeatMode !== "none" ? root.theme.accent : root.theme.muted
                                onInkChanged: requestPaint()
                                onPaint: {
                                    const c = getContext("2d")
                                    c.clearRect(0, 0, width, height)
                                    c.save(); c.scale(width / 24, height / 24)
                                    c.strokeStyle = ink; c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round"
                                    c.beginPath(); c.moveTo(17, 4); c.lineTo(20, 7); c.lineTo(17, 10); c.stroke()
                                    c.beginPath(); c.moveTo(5, 11); c.lineTo(5, 9); c.quadraticCurveTo(5, 7, 7, 7); c.lineTo(20, 7); c.stroke()
                                    c.beginPath(); c.moveTo(7, 20); c.lineTo(4, 17); c.lineTo(7, 14); c.stroke()
                                    c.beginPath(); c.moveTo(19, 13); c.lineTo(19, 15); c.quadraticCurveTo(19, 17, 17, 17); c.lineTo(4, 17); c.stroke()
                                    c.restore()
                                }
                                Component.onCompleted: requestPaint()
                            }
                            Text {
                                visible: root.repeatMode === "one"
                                anchors.centerIn: parent
                                text: "1"
                                color: root.theme.accent
                                font.pixelSize: 9
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    Item { Layout.fillWidth: true; Layout.minimumWidth: 2 }

                    // Mute toggle
                    PlayerBtn {
                        btnSize: root.compactHeight ? 26 : 28
                        activeState: root.muted
                        enabled: !root.preview
                        Accessible.name: root.muted ? "Réactiver le son" : "Couper le son"
                        onClicked: root.toggleMute()
                        contentItem: Canvas {
                            property bool isMuted: root.muted
                            property color ink: root.muted ? "#ef7777" : root.theme.text
                            onIsMutedChanged: requestPaint()
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0, 0, width, height)
                                c.save(); c.scale(width / 24, height / 24)
                                c.fillStyle = ink; c.strokeStyle = ink; c.lineWidth = 2; c.lineCap = "round"
                                c.beginPath(); c.moveTo(4, 9); c.lineTo(8, 9); c.lineTo(13, 5); c.lineTo(13, 19); c.lineTo(8, 15); c.lineTo(4, 15); c.closePath(); c.fill()
                                if (isMuted) {
                                    c.beginPath(); c.moveTo(16, 9); c.lineTo(21, 15); c.moveTo(21, 9); c.lineTo(16, 15); c.stroke()
                                } else {
                                    c.beginPath(); c.arc(14, 12, 4, -0.7, 0.7); c.stroke()
                                    c.beginPath(); c.arc(14, 12, 7, -0.7, 0.7); c.stroke()
                                }
                                c.restore()
                            }
                            Component.onCompleted: requestPaint()
                        }
                    }

                    // Horizontal Volume slider (themed, touch-safe)
                    Item {
                        id: volSlider
                        Layout.preferredWidth: root.compactHeight ? 58 : 76
                        Layout.preferredHeight: 24
                        visible: root.width >= 260
                        readonly property real visualVol: root.muted ? 0 : root.volumeLevel
                        Design.EdgeSliderTrack {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 6
                            color: root.theme.surface
                            border.width: 1
                            border.color: root.theme.border
                            fillColor: root.muted ? root.theme.muted : root.theme.accent
                            fraction: volSlider.visualVol
                            vertical: false
                        }
                        Rectangle {
                            width: 12; height: 12; radius: 6
                            y: (parent.height - height) / 2
                            x: Math.max(0, Math.min(parent.width - width, volSlider.visualVol * parent.width - width / 2))
                            color: root.theme.text
                            border.width: 1
                            border.color: root.theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.preview
                            preventStealing: true
                            cursorShape: Qt.PointingHandCursor
                            function apply(mx) { root.setVolume(mx / Math.max(1, width)) }
                            onPressed: mouse => apply(mouse.x)
                            onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
                        }
                    }
                }
            }

            // RIGHT COLUMN (or Overlay in compact mode): Standard Playlists + Tracks
            Rectangle {
                id: playlistPane
                visible: root.showSidePlaylist || root.showOverlayPlaylist
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: root.showSidePlaylist ? 44 : 100
                radius: 6
                color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.55)
                border.width: 1
                border.color: root.theme.border
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 5

                    // Playlist header + actions
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        PlayerBtn {
                            visible: root.showOverlayPlaylist
                            btnSize: 22
                            onClicked: root.playlistOpen = false
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: "‹"
                                color: root.theme.text
                                font.pixelSize: 14
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.preview ? "PLAYLISTS · 4" : ((root.currentPlaylistName || "PLAYLIST").toUpperCase() + " · " + root.tracks.length)
                            color: root.theme.accent
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        PlayerBtn {
                            btnSize: 22
                            enabled: !root.preview
                            activeState: root.creatingPlaylist
                            Accessible.name: "Nouvelle playlist"
                            onClicked: {
                                root.creatingPlaylist = !root.creatingPlaylist
                                root.confirmDeleteId = ""
                                if (root.creatingPlaylist) newPlaylistInput.forceActiveFocus()
                            }
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: root.creatingPlaylist ? root.theme.accent : root.theme.text
                                font.pixelSize: 13
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }

                        PlayerBtn {
                            btnSize: 22
                            enabled: !root.preview
                            Accessible.name: "Importer une playlist standard"
                            onClicked: root.openImportPlaylistPicker()
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: "⤓"
                                color: root.theme.text
                                font.pixelSize: 11
                                textFormat: Text.PlainText
                            }
                        }

                        PlayerBtn {
                            visible: !root.preview && root.currentPlaylistEditable
                            btnSize: 22
                            Accessible.name: "Ajouter des pistes"
                            onClicked: root.openAddFilesPicker()
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: "♪+"
                                color: root.theme.accent
                                font.pixelSize: 10
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }

                        PlayerBtn {
                            visible: !root.preview && root.currentPlaylistEditable
                            btnSize: 22
                            danger: root.confirmDeleteId === root.currentPlaylistId
                            Accessible.name: "Supprimer la playlist"
                            onClicked: {
                                if (root.confirmDeleteId === root.currentPlaylistId) {
                                    root.runMutation("delete", ["delete", root.currentPlaylistId])
                                } else {
                                    root.confirmDeleteId = root.currentPlaylistId
                                }
                            }
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: root.confirmDeleteId === root.currentPlaylistId ? "✓" : "×"
                                color: root.confirmDeleteId === root.currentPlaylistId ? "#ef7777" : root.theme.muted
                                font.pixelSize: 12
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }

                        PlayerBtn {
                            btnSize: 22
                            enabled: !root.preview
                            Accessible.name: "Actualiser"
                            onClicked: root.refreshLibrary()
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: "↻"
                                color: root.theme.muted
                                font.pixelSize: 12
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Inline new playlist form (.m3u8)
                    RowLayout {
                        visible: !root.preview && root.creatingPlaylist
                        Layout.fillWidth: true
                        spacing: 4
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            radius: 4
                            color: root.theme.panel
                            border.width: 1
                            border.color: newPlaylistInput.activeFocus ? root.theme.accent : root.theme.border
                            TextInput {
                                id: newPlaylistInput
                                anchors.fill: parent
                                anchors.leftMargin: 6; anchors.rightMargin: 6
                                verticalAlignment: TextInput.AlignVCenter
                                color: root.theme.text
                                font.pixelSize: 11
                                clip: true
                                maximumLength: 80
                                Keys.onReturnPressed: createPlBtn.clicked()
                                Keys.onEscapePressed: { text = ""; root.creatingPlaylist = false }
                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Nom playlist (.m3u8)…"
                                    color: root.theme.muted
                                    font.pixelSize: 11
                                    visible: !newPlaylistInput.text
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                        PlayerBtn {
                            id: createPlBtn
                            btnSize: 24
                            primary: true
                            onClicked: {
                                const name = newPlaylistInput.text.trim()
                                if (name.length > 0) {
                                    root.runMutation("create", ["create", name])
                                    newPlaylistInput.text = ""
                                    root.creatingPlaylist = false
                                }
                            }
                            contentItem: Text {
                                anchors.centerIn: parent
                                text: "OK"
                                color: root.theme.black || "#070a10"
                                font.pixelSize: 10
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Horizontal playlists selector strip
                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        visible: root.preview || root.playlists.length > 1
                        contentWidth: playlistRow.implicitWidth
                        contentHeight: 24
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Row {
                            id: playlistRow
                            spacing: 4
                            Repeater {
                                model: root.preview ? [{ id: "__folder__", name: "Dossier", format: "DIR", count: 4 }, { id: "managed:Favoris.m3u8", name: "Favoris", format: "M3U8", count: 12 }] : root.playlists
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: root.preview ? (modelData.id === "__folder__") : (modelData.id === root.currentPlaylistId)
                                    height: 22
                                    width: plChipText.implicitWidth + 14
                                    radius: 11
                                    color: active ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.22) : root.theme.panel
                                    border.width: 1
                                    border.color: active ? root.theme.accent : root.theme.border
                                    Text {
                                        id: plChipText
                                        anchors.centerIn: parent
                                        text: modelData.name + " (" + modelData.count + ")"
                                        color: active ? root.theme.accent : root.theme.text
                                        font.pixelSize: 10
                                        font.bold: active
                                        textFormat: Text.PlainText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !root.preview
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.confirmDeleteId = ""
                                            root.loadPlaylistById(modelData.id, false)
                                            root.activePlaylistSelected(modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Quick track filter (shown when playlist has more than 6 tracks)
                    Rectangle {
                        visible: !root.preview && root.tracks.length > 6 && !root.compactHeight
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: 4
                        color: root.theme.panel
                        border.width: 1
                        border.color: trackFilterInput.activeFocus ? root.theme.accent : root.theme.border
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6; anchors.rightMargin: 4
                            spacing: 4
                            TextInput {
                                id: trackFilterInput
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                color: root.theme.text
                                font.pixelSize: 11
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
                                    font.pixelSize: 10
                                    visible: !trackFilterInput.text
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                            Text {
                                visible: root.searchQuery.length > 0
                                text: "×"
                                color: root.theme.muted
                                font.pixelSize: 12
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

                    // Tracks list with subtle auto-hiding scrollbar and reserved gutter
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        ListView {
                            id: trackList
                            anchors.fill: parent
                            clip: true
                            spacing: 3
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.filteredTracks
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
                                readonly property bool isCurrent: root.preview ? (index === 0) : (origIdx === root.currentIndex)
                                width: Math.max(0, trackList.width - 9)
                                height: 32
                                radius: 5
                                color: isCurrent
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                    : rowMouse.containsMouse ? Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.9) : root.theme.panel
                                border.width: 1
                                border.color: isCurrent ? root.theme.accent : "transparent"

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.playIndex(row.origIdx, true)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 6
                                    spacing: 5

                                    Rectangle {
                                        id: rowThumbBox
                                        visible: !root.preview && !!(row.modelData.coverUrl) && rowThumbImg.status === Image.Ready
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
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

                                    Text {
                                        visible: !rowThumbBox.visible
                                        text: row.isCurrent ? (root.isPlaying ? "▶" : "•") : String(row.origIdx + 1)
                                        color: row.isCurrent ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 10
                                        font.bold: row.isCurrent
                                        Layout.preferredWidth: 16
                                        horizontalAlignment: Text.AlignHCenter
                                        textFormat: Text.PlainText
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Text {
                                            Layout.fillWidth: true
                                            text: row.modelData.title || row.modelData.fileName || "Piste"
                                            color: row.isCurrent ? root.theme.accent : root.theme.text
                                            font.pixelSize: 11
                                            font.bold: row.isCurrent
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            visible: !!(row.modelData.artist)
                                            Layout.fillWidth: true
                                            text: row.modelData.artist || ""
                                            color: root.theme.muted
                                            font.pixelSize: 9
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    Text {
                                        visible: root.prefs.showFormatBadge && !!(row.modelData.format)
                                        text: row.modelData.format || ""
                                        color: row.modelData.lossless ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 9
                                        font.bold: !!row.modelData.lossless
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        visible: (row.modelData.duration || 0) > 0
                                        text: MusicLogic.formatTime((row.modelData.duration || 0) * 1000)
                                        color: root.theme.muted
                                        font.pixelSize: 10
                                        textFormat: Text.PlainText
                                    }

                                    // Edit controls on managed .m3u8 playlists (move up / move down / remove)
                                    Row {
                                        visible: !root.preview && root.currentPlaylistEditable && root.searchQuery.length === 0
                                        spacing: 2
                                        Text {
                                            text: "↑"
                                            color: row.origIdx > 0 ? root.theme.muted : Qt.rgba(root.mutedCol.r, root.mutedCol.g, root.mutedCol.b, 0.3)
                                            font.pixelSize: 11
                                            textFormat: Text.PlainText
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: row.origIdx > 0
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runMutation("move", ["move-track", root.currentPlaylistId, String(row.origIdx), String(row.origIdx - 1)])
                                            }
                                        }
                                        Text {
                                            text: "↓"
                                            color: row.origIdx < root.tracks.length - 1 ? root.theme.muted : Qt.rgba(root.mutedCol.r, root.mutedCol.g, root.mutedCol.b, 0.3)
                                            font.pixelSize: 11
                                            textFormat: Text.PlainText
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: row.origIdx < root.tracks.length - 1
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runMutation("move", ["move-track", root.currentPlaylistId, String(row.origIdx), String(row.origIdx + 1)])
                                            }
                                        }
                                        Text {
                                            text: "×"
                                            color: "#ef7777"
                                            font.pixelSize: 12
                                            font.bold: true
                                            textFormat: Text.PlainText
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runMutation("remove", ["remove-track", root.currentPlaylistId, String(row.origIdx)])
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: !root.preview && root.filteredTracks.length === 0
                            anchors.centerIn: parent
                            width: parent.width - 16
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            color: root.theme.muted
                            font.pixelSize: 11
                            text: root.currentPlaylistEditable
                                ? "Playlist vide. Clique sur ♪+ pour ajouter des fichiers audio."
                                : "Aucun fichier audio trouvé dans ce dossier.\nConfigure le chemin dans Studio (MP3, FLAC, WAV, OPUS, OGG, ALAC…)."
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}

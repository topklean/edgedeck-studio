import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "StudioPalette.js" as StudioPalette
import "../widgets/MusicPlayer.js" as MusicLogic

ColumnLayout {
    id: panel
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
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
    readonly property var editorColors: StudioPalette.forItem(panel)
    readonly property var selected: win ? win.selected : null
    readonly property var musicSvc: (win && win.service && win.service.musicService) ? win.service.musicService : null
    readonly property bool musicIndexing: !!(musicSvc && musicSvc.indexing)
    readonly property bool musicEnriching: !!(musicSvc && musicSvc.enriching)
    property var enrichConfig: ({
        enabled: false, fetchCovers: true, fetchGenre: true, fetchMetadata: true,
        onlyMissing: true, useMusicBrainz: true, useDeezer: true, useItunes: true,
        useDiscogs: false, useAcoustid: false, hasAcoustidKey: false,
        hasDiscogsToken: false, fpcalcAvailable: false
    })
    property var enrichStats: ({
        totalTracks: 0, totalAlbums: 0, missingCoverTracks: 0, missingGenreTracks: 0,
        missingCoverAlbums: 0, missingGenreAlbums: 0, enrichedTracks: 0, cachedFailures: 0
    })
    property string enrichMessage: ""
    readonly property bool editable: !!selected && selected.kind === "music_player" && !!win.store && win.store.ready
    readonly property var prefs: {
        if (win && win.store) win.store.revision
        return selected && selected.kind === "music_player"
            ? JSON.parse(MusicLogic.effective(win.store, selected.wid))
            : JSON.parse(MusicLogic.preferences("{}"))
    }
    readonly property string backendScript: Quickshell.shellDir + "/backend/music_library.py"
    readonly property string primaryPath: selected ? (selected.path || "") : ""
    property var libraryConfig: ({ folders: [], excludedFolders: [], useDefaultMusicDir: true, persisted: false })
    readonly property var configuredFolders: Array.isArray(libraryConfig.folders) ? libraryConfig.folders : []
    readonly property var excludedFolders: Array.isArray(libraryConfig.excludedFolders) ? libraryConfig.excludedFolders : []
    readonly property bool useDefaultMusicDir: libraryConfig.useDefaultMusicDir !== false
    readonly property string pickerStartDir: configuredFolders.length > 0 ? configuredFolders[0] : primaryPath
    property string pickerMessage: ""
    property var managedPlaylists: []
    property bool busy: false
    property int _ignoreNextSync: 0

    Layout.fillWidth: true
    spacing: 8

    function setSetting(key, value) {
        if (!editable) return
        win.store.setPluginSetting(selected.wid, MusicLogic.contract, key, value)
    }

    function runLibraryConfigMutation(mode, args, successMsg) {
        if (!editable || actionProc.running) return
        pickerMessage = ""
        actionProc.mode = mode
        actionProc.successMessage = successMsg || ""
        actionProc.command = ["python3", backendScript].concat(args)
        actionProc.running = true
    }

    function addSourceFolder(rawPath) {
        const cleaned = (rawPath || "").trim()
        if (!cleaned) return
        runLibraryConfigMutation("lib-config", ["add-folder", cleaned, primaryPath], tr("studio.music.folderAdded", { path: cleaned }, "Dossier ajouté au profil : " + cleaned))
    }

    function removeSourceFolder(folderPath) {
        if (!folderPath) return
        runLibraryConfigMutation("lib-config", ["remove-folder", folderPath, primaryPath], tr("studio.music.folderRemoved", null, "Dossier retiré du profil (fichiers locaux conservés)."))
    }

    function removeDefaultMusicDir() {
        runLibraryConfigMutation("lib-config", ["set-default-dir", "false", primaryPath], tr("studio.music.defaultDirRemoved", null, "Dossier ~/Music retiré du profil (fichiers locaux conservés)."))
    }

    function restoreDefaultMusicDir() {
        runLibraryConfigMutation("lib-config", ["set-default-dir", "true", primaryPath], tr("studio.music.defaultDirRestored", null, "Dossier ~/Music réactivé pour ce profil."))
    }

    function restoreExcludedFolder(dirPath) {
        if (!dirPath) return
        runLibraryConfigMutation("lib-config", ["restore-excluded", dirPath], tr("studio.music.folderRestored", null, "Dossier réaffiché."))
    }

    function clearExcludedFolders() {
        runLibraryConfigMutation("lib-config", ["clear-excluded"], tr("studio.music.allFoldersRestored", null, "Tous les dossiers masqués ont été réaffichés."))
    }

    function notifyDeckLibraryChanged() {
        if (!win || !win.store || typeof win.store.notifyMusicLibraryChanged !== "function") return
        _ignoreNextSync++
        win.store.notifyMusicLibraryChanged()
    }

    function refreshPlaylists() {
        if (!visible || !editable) return
        if (plListProc.running) { plListProc.pendingRefresh = true; return }
        plListProc.command = ["python3", backendScript, "list", primaryPath, "--fast"]
        plListProc.running = true
    }

    function refreshEnrichStatus() {
        if (!visible || !editable) return
        if (enrichStatusProc.running) { enrichStatusProc.pendingRefresh = true; return }
        enrichStatusProc.command = ["python3", backendScript, "enrich-status"]
        enrichStatusProc.running = true
    }

    function saveEnrichConfigPatch(patch, feedbackText) {
        if (!editable || enrichSaveProc.running) return
        enrichMessage = ""
        enrichSaveProc.successMessage = feedbackText || ""
        enrichSaveProc.payloadLine = JSON.stringify(patch || {}) + "\n"
        enrichSaveProc.command = ["python3", backendScript, "enrich-save-config", "--stdin"]
        enrichSaveProc.running = true
    }

    function resetEnrichCacheAction() {
        if (!editable || enrichResetProc.running) return
        enrichMessage = ""
        enrichResetProc.command = ["python3", backendScript, "enrich-reset-cache"]
        enrichResetProc.running = true
    }

    Connections {
        target: panel.musicSvc
        function onEnrichFinished() {
            if (panel.visible && panel.editable) panel.refreshEnrichStatus()
        }
    }

    Connections {
        target: panel.win ? panel.win.store : null
        function onMusicLibraryRevisionChanged() {
            if (panel._ignoreNextSync > 0) {
                panel._ignoreNextSync--
                return
            }
            if (panel.visible && panel.editable) {
                panel.refreshPlaylists()
                panel.refreshEnrichStatus()
            }
        }
    }

    onVisibleChanged: if (visible) { refreshPlaylists(); refreshEnrichStatus() }
    onSelectedChanged: if (visible) { pickerMessage = ""; enrichMessage = ""; refreshPlaylists(); refreshEnrichStatus() }

    Process {
        id: enrichStatusProc
        property string buffer: ""
        property bool handled: false
        property bool pendingRefresh: false
        stdout: SplitParser {
            onRead: line => {
                enrichStatusProc.buffer += line + "\n"
                enrichStatusProc.tryConsume(line)
            }
        }
        onRunningChanged: if (running) { buffer = ""; handled = false }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && data.ok) {
                    handled = true
                    if (data.config) panel.enrichConfig = data.config
                    if (data.stats) panel.enrichStats = data.stats
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (!enrichStatusProc.handled) {
                try {
                    const data = JSON.parse(enrichStatusProc.buffer.trim() || "{}")
                    if (data && data.ok) {
                        enrichStatusProc.handled = true
                        if (data.config) panel.enrichConfig = data.config
                        if (data.stats) panel.enrichStats = data.stats
                    }
                } catch (e) {}
            }
            if (enrichStatusProc.pendingRefresh) {
                enrichStatusProc.pendingRefresh = false
                panel.refreshEnrichStatus()
            }
        })
    }

    Process {
        id: enrichSaveProc
        stdinEnabled: true
        property string buffer: ""
        property bool handled: false
        property string payloadLine: ""
        property string successMessage: ""
        stdout: SplitParser {
            onRead: line => {
                enrichSaveProc.buffer += line + "\n"
                enrichSaveProc.tryConsume(line)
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
                    if (data.ok && data.config) {
                        panel.enrichConfig = data.config
                        if (enrichSaveProc.successMessage) panel.enrichMessage = enrichSaveProc.successMessage
                    } else if (data.error) {
                        panel.enrichMessage = "Erreur enregistrement : " + data.error
                    }
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (!enrichSaveProc.handled) {
                try {
                    const data = JSON.parse(enrichSaveProc.buffer.trim() || "{}")
                    if (data && data.ok && data.config) {
                        enrichSaveProc.handled = true
                        panel.enrichConfig = data.config
                        if (enrichSaveProc.successMessage) panel.enrichMessage = enrichSaveProc.successMessage
                    }
                } catch (e) {}
            }
        })
    }

    Process {
        id: enrichResetProc
        property string buffer: ""
        stdout: SplitParser { onRead: line => enrichResetProc.buffer += line + "\n" }
        onRunningChanged: if (running) buffer = ""
        onExited: (code) => Qt.callLater(() => {
            try {
                const data = JSON.parse(enrichResetProc.buffer.trim() || "{}")
                if (data && data.ok) {
                    panel.enrichMessage = panel.tr("studio.music.cacheCleared", { count: data.clearedCache || 0 }, "Cache d’échecs vidé (" + (data.clearedCache || 0) + " entrée(s)).")
                    panel.refreshEnrichStatus()
                }
            } catch (e) {}
        })
    }

    Process {
        id: plListProc
        property string buffer: ""
        property bool handled: false
        property bool pendingRefresh: false
        stdout: SplitParser {
            onRead: line => {
                plListProc.buffer += line + "\n"
                plListProc.tryConsume(line)
            }
        }
        onRunningChanged: if (running) { buffer = ""; handled = false }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && data.ok && Array.isArray(data.playlists)) {
                    handled = true
                    panel.managedPlaylists = data.playlists.filter(p => p.kind === "managed")
                    if (data.libraryConfig && typeof data.libraryConfig === "object")
                        panel.libraryConfig = data.libraryConfig
                }
            } catch (e) {}
        }
        onExited: (code) => Qt.callLater(() => {
            if (!plListProc.handled) {
                try {
                    const data = JSON.parse(plListProc.buffer.trim() || "{}")
                    if (data.ok && Array.isArray(data.playlists)) {
                        plListProc.handled = true
                        panel.managedPlaylists = data.playlists.filter(p => p.kind === "managed")
                        if (data.libraryConfig && typeof data.libraryConfig === "object")
                            panel.libraryConfig = data.libraryConfig
                    }
                } catch (e) {}
            }
            if (plListProc.pendingRefresh) {
                plListProc.pendingRefresh = false
                panel.refreshPlaylists()
            }
        })
    }

    Process {
        id: actionProc
        property string buffer: ""
        property bool handled: false
        property string mode: ""
        property string targetPlaylistId: ""
        property string successMessage: ""
        property var queuedAction: null
        stdout: SplitParser {
            onRead: line => {
                actionProc.buffer += line + "\n"
                actionProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            panel.busy = running
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && ("ok" in data || "cancelled" in data)) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function applyResult(data) {
            if (actionProc.mode === "lib-config") {
                if (data.ok && data.config) {
                    panel.libraryConfig = data.config
                    if (actionProc.successMessage) panel.pickerMessage = actionProc.successMessage
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = panel.tr("studio.music.libConfigError", { error: data.error || panel.tr("studio.music.genericError", null, "erreur") }, "Erreur configuration bibliothèque : " + (data.error || "erreur"))
                }
            } else if (actionProc.mode === "pick-folder") {
                if (data.ok && data.path && panel.editable) {
                    actionProc.queuedAction = {
                        mode: "lib-config",
                        args: ["add-folder", data.path, panel.primaryPath],
                        msg: panel.tr("studio.music.folderAdded", { path: data.path }, "Dossier ajouté au profil : " + data.path)
                    }
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (actionProc.mode === "pick-exclude-folder") {
                if (data.ok && data.path && panel.editable) {
                    actionProc.queuedAction = {
                        mode: "lib-config",
                        args: ["exclude-folder", data.path, panel.primaryPath],
                        msg: panel.tr("studio.music.subfolderHidden", null, "Sous-dossier masqué pour ce profil (fichiers locaux conservés).")
                    }
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (actionProc.mode === "pick-playlist") {
                if (data.ok && data.path) {
                    actionProc.mode = "import"
                    actionProc.command = ["python3", panel.backendScript, "import", data.path]
                    actionProc.running = true
                    return
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (actionProc.mode === "import") {
                if (data.ok) {
                    panel.pickerMessage = panel.tr("studio.music.playlistImported", { name: data.name, count: data.count }, "Playlist importée : " + data.name + " (" + data.count + " pistes)")
                    if (data.playlistId) panel.setSetting("activePlaylist", data.playlistId)
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = panel.tr("studio.music.importFailed", { error: data.error || panel.tr("studio.music.genericError", null, "erreur") }, "Import impossible : " + (data.error || "erreur"))
                }
            } else if (actionProc.mode === "create") {
                if (data.ok) {
                    panel.pickerMessage = panel.tr("studio.music.playlistCreated", { name: data.name }, "Playlist créée : " + data.name + " (.m3u8)")
                    if (data.playlistId) panel.setSetting("activePlaylist", data.playlistId)
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = panel.tr("studio.music.createFailed", { error: data.error || panel.tr("studio.music.invalidName", null, "nom invalide") }, "Création impossible : " + (data.error || "nom invalide"))
                }
            } else if (actionProc.mode === "pick-files") {
                if (data.ok && Array.isArray(data.paths) && data.paths.length > 0 && actionProc.targetPlaylistId) {
                    actionProc.mode = "add-tracks"
                    actionProc.command = ["python3", panel.backendScript, "add-tracks", actionProc.targetPlaylistId].concat(data.paths)
                    actionProc.running = true
                    return
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (actionProc.mode === "add-tracks") {
                if (data.ok) {
                    const msg = MusicLogic.formatAddFeedback(data.name || "", data.added, data.skippedDuplicates, panel.i18n)
                    panel.pickerMessage = msg || panel.tr("studio.music.tracksAddedSummary", { added: data.added, total: data.count }, data.added + " piste(s) ajoutée(s) (" + data.count + " au total).")
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = panel.tr("studio.music.addFailed", { error: data.error || panel.tr("studio.music.genericError", null, "erreur") }, "Ajout impossible : " + (data.error || "erreur"))
                }
            } else if (actionProc.mode === "delete") {
                if (data.ok) {
                    panel.pickerMessage = panel.tr("studio.music.playlistDeleted", null, "Playlist supprimée.")
                    panel.managedPlaylists = panel.managedPlaylists.filter(p => p.id !== data.playlistId)
                    if (panel.prefs.activePlaylist === data.playlistId)
                        panel.setSetting("activePlaylist", "__folder__")
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else if (data.error) {
                    panel.pickerMessage = panel.tr("studio.music.deleteFailed", { error: data.error }, "Suppression impossible : " + data.error)
                }
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (!actionProc.handled) {
                try {
                    const data = JSON.parse(actionProc.buffer.trim() || "{}")
                    actionProc.handled = true
                    actionProc.applyResult(data)
                } catch (e) {
                    panel.pickerMessage = panel.tr("studio.music.libraryOpError", null, "Erreur opération bibliothèque.")
                }
            }
            if (actionProc.queuedAction) {
                const next = actionProc.queuedAction
                actionProc.queuedAction = null
                panel.runLibraryConfigMutation(next.mode, next.args, next.msg)
            }
        })
    }

    StudioFold {
        title: panel.tr("studio.music.libraryFold", null, "Bibliothèque et playlists")
        expanded: true
        Layout.fillWidth: true

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.foldersLabel", null, "Dossiers sources du profil (fichiers locaux jamais supprimés)") }
        StudioSmallText {
            theme: panel.editorColors
            text: panel.tr("studio.music.foldersNote", null, "Partagés par tous les lecteurs de musique de ce profil et conservés même si tu supprimes le widget.")
        }

        // S1: Live library indexing progress card + Re-index / Stop controls
        Rectangle {
            id: studioIndexProgressCard
            Layout.fillWidth: true
            implicitHeight: idxCardCol.implicitHeight + 14
            radius: 6
            color: panel.musicIndexing
                ? Qt.rgba(panel.editorColors.accent.r, panel.editorColors.accent.g, panel.editorColors.accent.b, 0.10)
                : panel.editorColors.surface
            border.width: 1
            border.color: panel.musicIndexing ? panel.editorColors.accent : panel.editorColors.border

            ColumnLayout {
                id: idxCardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 7
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Rectangle {
                        visible: panel.musicIndexing
                        width: 7; height: 7; radius: 4
                        color: panel.editorColors.accent
                        SequentialAnimation on opacity {
                            running: panel.musicIndexing
                            loops: Animation.Infinite
                            NumberAnimation { from: 1.0; to: 0.25; duration: 600 }
                            NumberAnimation { from: 0.25; to: 1.0; duration: 600 }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: panel.musicIndexing
                            ? (panel.musicSvc ? panel.musicSvc.indexStatusText : panel.tr("studio.music.indexing", null, "Indexation en cours…"))
                            : (panel.tr("studio.music.indexReady", null, "Index SQLite prêt") + (panel.musicSvc && panel.musicSvc.totalTracksCount > 0 ? panel.tr("studio.music.tracksCountSuffix", { count: panel.musicSvc.totalTracksCount }, " · " + panel.musicSvc.totalTracksCount + " pistes") : ""))
                        color: panel.musicIndexing ? panel.editorColors.accent : panel.editorColors.text
                        font.pixelSize: 11
                        font.bold: panel.musicIndexing
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    StudioButton {
                        id: studioReindexBtn
                        visible: !panel.musicIndexing
                        text: panel.tr("studio.music.reindex", null, "Ré-indexer")
                        enabled: panel.editable && !!panel.musicSvc
                        onClicked: if (panel.musicSvc) panel.musicSvc.rescanLibrary()
                    }
                    StudioButton {
                        id: studioStopIndexBtn
                        visible: panel.musicIndexing
                        text: panel.tr("studio.music.stop", null, "Stop")
                        enabled: !!panel.musicSvc
                        onClicked: if (panel.musicSvc) panel.musicSvc.cancelIndexScan()
                    }
                }

                Item {
                    visible: panel.musicIndexing
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    clip: true
                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: panel.editorColors.border
                    }
                    Rectangle {
                        id: studioIdxFill
                        height: parent.height
                        radius: 3
                        readonly property int pct: panel.musicSvc ? panel.musicSvc.indexPercent : -1
                        width: pct >= 0 ? Math.max(8, parent.width * (pct / 100.0)) : Math.max(36, parent.width * 0.26)
                        x: pct >= 0 ? 0 : indetStudioX
                        color: panel.editorColors.accent
                        property real indetStudioX: 0
                        SequentialAnimation on indetStudioX {
                            running: panel.musicIndexing && studioIdxFill.pct < 0
                            loops: Animation.Infinite
                            NumberAnimation { from: -studioIdxFill.width; to: studioIdxFill.parent.width; duration: 1100; easing.type: Easing.InOutQuad }
                        }
                        Behavior on width { enabled: studioIdxFill.pct >= 0; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    visible: panel.musicIndexing && !!(panel.musicSvc && panel.musicSvc.indexCurrentFolder)
                    Layout.fillWidth: true
                    text: panel.tr("studio.music.folderPrefix", { path: panel.musicSvc ? panel.musicSvc.indexCurrentFolder : "" }, "Dossier : " + (panel.musicSvc ? panel.musicSvc.indexCurrentFolder : ""))
                    color: panel.editorColors.muted
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }

        // Active profile source folders with 1-click remove
        ColumnLayout {
            id: sourceFoldersList
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: panel.configuredFolders
                delegate: RowLayout {
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 6
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: MusicLogic.folderBaseName(modelData)
                            color: panel.editorColors.text
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData
                            color: panel.editorColors.muted
                            font.pixelSize: 10
                            elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                        }
                    }
                    StudioButton {
                        text: panel.tr("studio.music.remove", null, "Enlever")
                        enabled: panel.editable && !panel.busy
                        onClicked: panel.removeSourceFolder(modelData)
                    }
                }
            }

            // Default ~/Music fallback row (can be removed cleanly!)
            RowLayout {
                visible: panel.configuredFolders.length === 0 && panel.useDefaultMusicDir
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: panel.tr("studio.music.defaultMusicDir", null, "Dossier Musique par défaut (~/Music)")
                    color: panel.editorColors.text
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                StudioButton {
                    text: panel.tr("studio.music.remove", null, "Enlever")
                    enabled: panel.editable && !panel.busy
                    onClicked: panel.removeDefaultMusicDir()
                }
            }

            // Empty state when all folders were explicitly removed
            RowLayout {
                visible: panel.configuredFolders.length === 0 && !panel.useDefaultMusicDir
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: panel.tr("studio.music.noSourceFolders", null, "Aucun dossier source (seules tes playlists .m3u8 sont actives).")
                    color: panel.editorColors.muted
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
                StudioButton {
                    text: "~/Music"
                    enabled: panel.editable && !panel.busy
                    onClicked: panel.restoreDefaultMusicDir()
                }
            }
        }

        // Manual path entry + Add button (works for folders or external playlist files)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TextField {
                id: addFolderInput
                Layout.fillWidth: true
                implicitHeight: 32
                color: panel.editorColors.text
                placeholderTextColor: panel.editorColors.muted
                font.pixelSize: 12
                placeholderText: panel.tr("studio.music.addPathPlaceholder", null, "Ajouter un chemin de dossier ou fichier playlist…")
                maximumLength: 2000
                background: StudioControlBackground {
                    owner: addFolderInput
                    ink: panel.editorColors
                    down: false
                    focused: addFolderInput.activeFocus
                    radius: 4
                }
                onAccepted: addFolderManualBtn.clicked()
            }
            StudioButton {
                id: addFolderManualBtn
                text: panel.tr("studio.music.add", null, "Ajouter")
                enabled: panel.editable && !panel.busy && addFolderInput.text.trim().length > 0
                onClicked: {
                    panel.addSourceFolder(addFolderInput.text)
                    addFolderInput.text = ""
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            StudioButton {
                Layout.fillWidth: true
                text: panel.tr("studio.music.addFolder", null, "+ Ajouter un dossier…")
                enabled: panel.editable && !panel.busy
                onClicked: {
                    panel.pickerMessage = ""
                    actionProc.mode = "pick-folder"
                    actionProc.command = ["python3", panel.backendScript, "pick-folder", panel.pickerStartDir]
                    actionProc.running = true
                }
            }
            StudioButton {
                Layout.fillWidth: true
                text: panel.tr("studio.music.importPlaylist", null, "Importer playlist…")
                enabled: panel.editable && !panel.busy
                onClicked: {
                    panel.pickerMessage = ""
                    actionProc.mode = "pick-playlist"
                    actionProc.command = ["python3", panel.backendScript, "pick-playlist", panel.pickerStartDir]
                    actionProc.running = true
                }
            }
        }

        // Excluded / hidden subfolders (reversible, persisted at profile level, never touches disk)
        ColumnLayout {
            id: excludedFoldersSection
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                StudioFieldLabel {
                    Layout.fillWidth: true
                    theme: panel.editorColors
                    text: panel.tr("studio.music.hiddenSubfolders", { count: panel.excludedFolders.length }, "Sous-dossiers masqués (" + panel.excludedFolders.length + ")")
                }
                StudioButton {
                    text: panel.tr("studio.music.hide", null, "Masquer…")
                    enabled: panel.editable && !panel.busy
                    onClicked: {
                        panel.pickerMessage = ""
                        actionProc.mode = "pick-exclude-folder"
                        actionProc.command = ["python3", panel.backendScript, "pick-folder", panel.pickerStartDir]
                        actionProc.running = true
                    }
                }
                StudioButton {
                    visible: panel.excludedFolders.length > 0
                    text: panel.tr("studio.music.showAll", null, "Tout réafficher")
                    enabled: panel.editable && !panel.busy
                    onClicked: panel.clearExcludedFolders()
                }
            }

            Repeater {
                model: panel.excludedFolders
                delegate: RowLayout {
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: MusicLogic.folderBaseName(modelData) + "  (" + modelData + ")"
                        color: panel.editorColors.muted
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                    }
                    StudioButton {
                        text: panel.tr("studio.music.unhide", null, "Réafficher")
                        enabled: panel.editable && !panel.busy
                        onClicked: panel.restoreExcludedFolder(modelData)
                    }
                }
            }
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.createPlaylistLabel", null, "Créer une playlist standard (.m3u8)") }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TextField {
                id: createInput
                Layout.fillWidth: true
                implicitHeight: 32
                color: panel.editorColors.text
                placeholderTextColor: panel.editorColors.muted
                font.pixelSize: 12
                placeholderText: panel.tr("studio.music.playlistNamePlaceholder", null, "Nom de la playlist…")
                maximumLength: 80
                background: StudioControlBackground {
                    owner: createInput
                    ink: panel.editorColors
                    down: false
                    focused: createInput.activeFocus
                    radius: 4
                }
                onAccepted: createPlAction.clicked()
            }
            StudioButton {
                id: createPlAction
                text: panel.tr("studio.music.create", null, "Créer")
                enabled: panel.editable && !panel.busy && createInput.text.trim().length > 0
                onClicked: {
                    const n = createInput.text.trim()
                    if (!n) return
                    actionProc.mode = "create"
                    actionProc.command = ["python3", panel.backendScript, "create", n]
                    actionProc.running = true
                    createInput.text = ""
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: panel.managedPlaylists.length > 0
            spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.managedPlaylistsLabel", null, "Playlists gérées (.m3u8)") }
            Repeater {
                model: panel.managedPlaylists
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        readonly property bool isActive: panel.prefs.activePlaylist === modelData.id
                        text: (isActive ? "● " : "") + modelData.name + " · " + MusicLogic.formatPlaylistMeta(modelData.count, modelData.totalDuration, "")
                        color: isActive ? panel.editorColors.accent : panel.editorColors.text
                        font.pixelSize: 12
                        font.bold: isActive
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        MouseArea {
                            anchors.fill: parent
                            enabled: panel.editable
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.setSetting("activePlaylist", modelData.id)
                        }
                    }
                    StudioButton {
                        text: panel.tr("studio.music.addTracks", null, "+ Pistes")
                        enabled: panel.editable && !panel.busy
                        onClicked: {
                            panel.pickerMessage = ""
                            actionProc.targetPlaylistId = modelData.id
                            actionProc.mode = "pick-files"
                            actionProc.command = ["python3", panel.backendScript, "pick-files", panel.selected ? panel.selected.path : ""]
                            actionProc.running = true
                        }
                    }
                    StudioButton {
                        text: panel.tr("studio.music.deleteShort", null, "Suppr.")
                        enabled: panel.editable && !panel.busy
                        onClicked: {
                            actionProc.mode = "delete"
                            actionProc.command = ["python3", panel.backendScript, "delete", modelData.id]
                            actionProc.running = true
                        }
                    }
                }
            }
        }

        StudioSmallText {
            visible: panel.pickerMessage.length > 0
            theme: panel.editorColors
            text: panel.pickerMessage
        }
        StudioSmallText {
            theme: panel.editorColors
            text: panel.tr("studio.music.formatsNote", null, "Formats audio : MP3, WAV, FLAC, ALAC/M4A, OGG, OPUS, AIFF, WavPack, APE, AAC, WMA… Playlists standard : M3U, M3U8, PLS, XSPF.")
        }
    }

    StudioFold {
        id: enrichFold
        title: panel.tr("studio.music.enrichFold", null, "Enrichissement en ligne (jaquettes & styles)")
        expanded: false
        Layout.fillWidth: true

        StudioSmallText {
            theme: panel.editorColors
            text: panel.tr("studio.music.enrichIntro", null, "Optionnel (désactivé par défaut). Les jaquettes, genres et identifications sont stockés uniquement dans SQLite et le cache local : tes fichiers audio ne sont jamais modifiés.")
        }

        StudioSwitch {
            id: enrichEnabledSwitch
            text: panel.tr("studio.music.enrichEnableSwitch", null, "Activer l’enrichissement en ligne pour ce profil")
            enabled: panel.editable
            checked: !!panel.enrichConfig.enabled
            onToggled: panel.saveEnrichConfigPatch({ enabled: checked }, checked ? panel.tr("studio.music.enrichEnabledMsg", null, "Enrichissement en ligne activé.") : panel.tr("studio.music.enrichDisabledMsg", null, "Enrichissement en ligne désactivé."))
        }

        // Live enrichment stats + progress card (S1 style)
        Rectangle {
            id: studioEnrichCard
            Layout.fillWidth: true
            implicitHeight: enrichCardCol.implicitHeight + 14
            radius: 6
            color: panel.musicEnriching
                ? Qt.rgba(panel.editorColors.accent.r, panel.editorColors.accent.g, panel.editorColors.accent.b, 0.10)
                : panel.editorColors.surface
            border.width: 1
            border.color: panel.musicEnriching ? panel.editorColors.accent : panel.editorColors.border

            ColumnLayout {
                id: enrichCardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 7
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Rectangle {
                        visible: panel.musicEnriching
                        width: 7; height: 7; radius: 4
                        color: panel.editorColors.accent
                        SequentialAnimation on opacity {
                            running: panel.musicEnriching
                            loops: Animation.Infinite
                            NumberAnimation { from: 1.0; to: 0.25; duration: 600 }
                            NumberAnimation { from: 0.25; to: 1.0; duration: 600 }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: panel.musicEnriching
                            ? (panel.musicSvc ? panel.musicSvc.indexStatusText : panel.tr("studio.music.enriching", null, "Enrichissement…"))
                            : panel.tr("studio.music.enrichStats", {
                                covers: panel.enrichStats.missingCoverAlbums || 0,
                                genres: panel.enrichStats.missingGenreAlbums || 0,
                                enriched: panel.enrichStats.enrichedTracks || 0
                            }, (panel.enrichStats.missingCoverAlbums || 0) + " album(s) sans jaquette · "
                               + (panel.enrichStats.missingGenreAlbums || 0) + " sans genre · "
                               + (panel.enrichStats.enrichedTracks || 0) + " piste(s) enrichies")
                        color: panel.musicEnriching ? panel.editorColors.accent : panel.editorColors.text
                        font.pixelSize: 11
                        font.bold: panel.musicEnriching
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                    StudioButton {
                        id: studioEnrichNowBtn
                        visible: !panel.musicEnriching
                        text: panel.tr("studio.music.enrichNow", null, "Enrichir")
                        enabled: panel.editable && !!panel.musicSvc && !!panel.enrichConfig.enabled && !panel.musicIndexing
                        onClicked: if (panel.musicSvc) panel.musicSvc.startBatchEnrich(200, false)
                    }
                    StudioButton {
                        id: studioStopEnrichBtn
                        visible: panel.musicEnriching
                        text: panel.tr("studio.music.stop", null, "Stop")
                        enabled: !!panel.musicSvc
                        onClicked: if (panel.musicSvc) panel.musicSvc.cancelEnrich()
                    }
                }

                Item {
                    visible: panel.musicEnriching
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    clip: true
                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: panel.editorColors.border
                    }
                    Rectangle {
                        id: studioEnrichFill
                        height: parent.height
                        radius: 3
                        readonly property int pct: panel.musicSvc ? panel.musicSvc.enrichPercent : -1
                        width: pct >= 0 ? Math.max(8, parent.width * (pct / 100.0)) : Math.max(36, parent.width * 0.26)
                        x: pct >= 0 ? 0 : indetEnrichX
                        color: panel.editorColors.accent
                        property real indetEnrichX: 0
                        SequentialAnimation on indetEnrichX {
                            running: panel.musicEnriching && studioEnrichFill.pct < 0
                            loops: Animation.Infinite
                            NumberAnimation { from: -studioEnrichFill.width; to: studioEnrichFill.parent.width; duration: 1100; easing.type: Easing.InOutQuad }
                        }
                        Behavior on width { enabled: studioEnrichFill.pct >= 0; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    visible: panel.musicEnriching && !!(panel.musicSvc && panel.musicSvc.enrichCurrentItem)
                    Layout.fillWidth: true
                    text: panel.tr("studio.music.albumPrefix", { name: panel.musicSvc ? panel.musicSvc.enrichCurrentItem : "" }, "Album : " + (panel.musicSvc ? panel.musicSvc.enrichCurrentItem : ""))
                    color: panel.editorColors.muted
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.enrichDataHeading", null, "Données à compléter") }
        StudioSwitch {
            text: panel.tr("studio.music.fetchCovers", null, "Télécharger les jaquettes manquantes (cache local)")
            enabled: panel.editable
            checked: panel.enrichConfig.fetchCovers !== false
            onToggled: panel.saveEnrichConfigPatch({ fetchCovers: checked })
        }
        StudioSwitch {
            text: panel.tr("studio.music.fetchGenres", null, "Récupérer les genres / styles musicaux")
            enabled: panel.editable
            checked: panel.enrichConfig.fetchGenre !== false
            onToggled: panel.saveEnrichConfigPatch({ fetchGenre: checked })
        }
        StudioSwitch {
            text: panel.tr("studio.music.onlyMissing", null, "Ne jamais écraser les tags/jaquettes locaux existants")
            enabled: panel.editable
            checked: panel.enrichConfig.onlyMissing !== false
            onToggled: panel.saveEnrichConfigPatch({ onlyMissing: checked })
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.publicSourcesHeading", null, "Sources publiques (sans clé API)") }
        StudioSwitch {
            text: panel.tr("studio.music.srcMusicBrainz", null, "MusicBrainz + Cover Art Archive (1 req/s, open source)")
            enabled: panel.editable
            checked: panel.enrichConfig.useMusicBrainz !== false
            onToggled: panel.saveEnrichConfigPatch({ useMusicBrainz: checked })
        }
        StudioSwitch {
            text: panel.tr("studio.music.srcDeezer", null, "Deezer (jaquettes & genres, 50 req/5 s)")
            enabled: panel.editable
            checked: panel.enrichConfig.useDeezer !== false
            onToggled: panel.saveEnrichConfigPatch({ useDeezer: checked })
        }
        StudioSwitch {
            text: panel.tr("studio.music.srcItunes", null, "iTunes Search (jaquettes HD & genre, ~20 req/min)")
            enabled: panel.editable
            checked: panel.enrichConfig.useItunes !== false
            onToggled: panel.saveEnrichConfigPatch({ useItunes: checked })
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.advancedSourcesHeading", null, "Sources avancées (clés optionnelles en chmod 0600)") }
        StudioSwitch {
            text: panel.tr("studio.music.srcDiscogs", null, "Discogs (styles très précis : Synthwave, Post-Rock…)")
            enabled: panel.editable
            checked: !!panel.enrichConfig.useDiscogs
            onToggled: panel.saveEnrichConfigPatch({ useDiscogs: checked })
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TextField {
                id: discogsTokenInput
                Layout.fillWidth: true
                implicitHeight: 30
                echoMode: TextInput.Password
                color: panel.editorColors.text
                placeholderTextColor: panel.editorColors.muted
                font.pixelSize: 11
                placeholderText: panel.enrichConfig.hasDiscogsToken ? panel.tr("studio.music.discogsSavedPlaceholder", null, "Token Discogs configuré (0600) — saisir pour remplacer") : panel.tr("studio.music.discogsPlaceholder", null, "Token personnel Discogs (optionnel)…")
                maximumLength: 256
                background: StudioControlBackground {
                    owner: discogsTokenInput
                    ink: panel.editorColors
                    down: false
                    focused: discogsTokenInput.activeFocus
                    radius: 4
                }
            }
            StudioButton {
                text: panel.tr("studio.music.save", null, "Sauver")
                enabled: panel.editable && discogsTokenInput.text.trim().length > 0
                onClicked: {
                    panel.saveEnrichConfigPatch({ discogsToken: discogsTokenInput.text.trim() }, panel.tr("studio.music.discogsSavedMsg", null, "Token Discogs enregistré (chmod 0600)."))
                    discogsTokenInput.text = ""
                }
            }
            StudioButton {
                visible: !!panel.enrichConfig.hasDiscogsToken
                text: panel.tr("studio.music.clear", null, "Effacer")
                enabled: panel.editable
                onClicked: panel.saveEnrichConfigPatch({ clearDiscogsToken: true }, panel.tr("studio.music.discogsClearedMsg", null, "Token Discogs supprimé."))
            }
        }

        StudioSwitch {
            text: panel.tr("studio.music.srcAcoustid", { status: panel.enrichConfig.fpcalcAvailable ? panel.tr("studio.music.fpcalcFound", null, "fpcalc détecté") : panel.tr("studio.music.fpcalcMissing", null, "fpcalc absent") }, "Empreinte audio AcoustID / Chromaprint (" + (panel.enrichConfig.fpcalcAvailable ? "fpcalc détecté" : "fpcalc absent") + ")")
            enabled: panel.editable
            checked: !!panel.enrichConfig.useAcoustid
            onToggled: panel.saveEnrichConfigPatch({ useAcoustid: checked })
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TextField {
                id: acoustidKeyInput
                Layout.fillWidth: true
                implicitHeight: 30
                echoMode: TextInput.Password
                color: panel.editorColors.text
                placeholderTextColor: panel.editorColors.muted
                font.pixelSize: 11
                placeholderText: panel.enrichConfig.hasAcoustidKey ? panel.tr("studio.music.acoustidSavedPlaceholder", null, "Clé AcoustID configurée (0600) — saisir pour remplacer") : panel.tr("studio.music.acoustidPlaceholder", null, "Clé API AcoustID gratuite (optionnelle)…")
                maximumLength: 256
                background: StudioControlBackground {
                    owner: acoustidKeyInput
                    ink: panel.editorColors
                    down: false
                    focused: acoustidKeyInput.activeFocus
                    radius: 4
                }
            }
            StudioButton {
                text: panel.tr("studio.music.save", null, "Sauver")
                enabled: panel.editable && acoustidKeyInput.text.trim().length > 0
                onClicked: {
                    panel.saveEnrichConfigPatch({ acoustidApiKey: acoustidKeyInput.text.trim() }, panel.tr("studio.music.acoustidSavedMsg", null, "Clé AcoustID enregistrée (chmod 0600)."))
                    acoustidKeyInput.text = ""
                }
            }
            StudioButton {
                visible: !!panel.enrichConfig.hasAcoustidKey
                text: panel.tr("studio.music.clear", null, "Effacer")
                enabled: panel.editable
                onClicked: panel.saveEnrichConfigPatch({ clearAcoustidKey: true }, panel.tr("studio.music.acoustidClearedMsg", null, "Clé AcoustID supprimée."))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            StudioButton {
                Layout.fillWidth: true
                text: panel.tr("studio.music.clearFailureCache", { count: panel.enrichStats.cachedFailures || 0 }, "Vider cache d’échecs (" + (panel.enrichStats.cachedFailures || 0) + ")")
                enabled: panel.editable && !panel.musicEnriching && (panel.enrichStats.cachedFailures || 0) > 0
                onClicked: panel.resetEnrichCacheAction()
            }
        }

        StudioSmallText {
            visible: panel.enrichMessage.length > 0
            theme: panel.editorColors
            text: panel.enrichMessage
        }
    }

    StudioFold {
        title: panel.tr("studio.music.playbackFold", null, "Waveform et lecture")
        expanded: true
        Layout.fillWidth: true

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.waveformMode", null, "Mode du waveform") }
        StudioComboBox {
            id: waveModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.WAVEFORM_MODES.map(m => MusicLogic.waveformModeLabel(m.id, panel.i18n)) }
            readonly property var ids: MusicLogic.WAVEFORM_MODES.map(m => m.id)
            Binding {
                target: waveModeCombo
                property: "currentIndex"
                value: Math.max(0, waveModeCombo.ids.indexOf(panel.prefs.waveformMode))
            }
            onActivated: panel.setSetting("waveformMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.waveformStyle", null, "Style visuel du waveform") }
        StudioComboBox {
            id: waveStyleCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.WAVEFORM_STYLES.map(s => MusicLogic.waveformStyleLabel(s.id, panel.i18n)) }
            readonly property var ids: MusicLogic.WAVEFORM_STYLES.map(s => s.id)
            Binding {
                target: waveStyleCombo
                property: "currentIndex"
                value: Math.max(0, waveStyleCombo.ids.indexOf(panel.prefs.waveformStyle))
            }
            onActivated: panel.setSetting("waveformStyle", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.defaultView", null, "Affichage par défaut") }
        StudioComboBox {
            id: viewModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.VIEW_MODES.map(m => MusicLogic.viewModeLabel(m.id, panel.i18n)) }
            readonly property var ids: MusicLogic.VIEW_MODES.map(m => m.id)
            Binding {
                target: viewModeCombo
                property: "currentIndex"
                value: Math.max(0, viewModeCombo.ids.indexOf(panel.prefs.viewMode))
            }
            onActivated: panel.setSetting("viewMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.groupsLayout", null, "Présentation Albums / Dossiers") }
        StudioComboBox {
            id: groupsLayoutCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.GROUPS_LAYOUTS.map(m => MusicLogic.groupsLayoutLabel(m.id, panel.i18n)) }
            readonly property var ids: MusicLogic.GROUPS_LAYOUTS.map(m => m.id)
            Binding {
                target: groupsLayoutCombo
                property: "currentIndex"
                value: Math.max(0, groupsLayoutCombo.ids.indexOf(panel.prefs.groupsLayout))
            }
            onActivated: panel.setSetting("groupsLayout", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.contentZoom", { zoom: panel.prefs.contentZoom }, "Zoom jaquettes & texte : " + panel.prefs.contentZoom + " %") }
        StudioSlider {
            id: contentZoomSlider
            Layout.fillWidth: true
            from: 85; to: 160; stepSize: 5
            enabled: panel.editable
            value: panel.prefs.contentZoom
            onMoved: panel.setSetting("contentZoom", Math.round(value))
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.sortMode", null, "Tri des pistes (réversible)") }
        StudioComboBox {
            id: sortModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.SORT_MODES.map(s => MusicLogic.sortModeLabel(s.id, panel.i18n)) }
            readonly property var ids: MusicLogic.SORT_MODES.map(s => s.id)
            Binding {
                target: sortModeCombo
                property: "currentIndex"
                value: Math.max(0, sortModeCombo.ids.indexOf(panel.prefs.sortMode))
            }
            onActivated: panel.setSetting("sortMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.repeatDefault", null, "Répétition par défaut") }
        StudioComboBox {
            id: repeatCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.REPEAT_MODES.map(r => MusicLogic.repeatModeLabel(r.id, panel.i18n)) }
            readonly property var ids: MusicLogic.REPEAT_MODES.map(r => r.id)
            Binding {
                target: repeatCombo
                property: "currentIndex"
                value: Math.max(0, repeatCombo.ids.indexOf(panel.prefs.repeatMode))
            }
            onActivated: panel.setSetting("repeatMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.initialVolume", { volume: panel.prefs.volume }, "Volume initial : " + panel.prefs.volume + " %") }
        StudioSlider {
            Layout.fillWidth: true
            from: 0; to: 100; stepSize: 1
            enabled: panel.editable
            value: panel.prefs.volume
            onMoved: panel.setSetting("volume", Math.round(value))
        }

        StudioSwitch {
            text: panel.tr("studio.music.continueOffPage", null, "Continuer la lecture hors page")
            enabled: panel.editable
            checked: panel.prefs.continueOffPage
            onToggled: panel.setSetting("continueOffPage", checked)
        }
        StudioSwitch {
            id: resumeSessionSwitch
            text: panel.tr("studio.music.resumeSession", null, "Reprendre la session précédente (piste, position, file)")
            enabled: panel.editable
            checked: panel.prefs.resumeSession
            onToggled: panel.setSetting("resumeSession", checked)
        }
        StudioSwitch {
            text: panel.tr("studio.music.showPlaylistPanel", null, "Afficher le panneau playlists (mode large)")
            enabled: panel.editable
            checked: panel.prefs.showPlaylist
            onToggled: panel.setSetting("showPlaylist", checked)
        }
        StudioSwitch {
            text: panel.tr("studio.music.showFormatBadges", null, "Afficher les badges de format (FLAC, WAV, MP3…)")
            enabled: panel.editable
            checked: panel.prefs.showFormatBadge
            onToggled: panel.setSetting("showFormatBadge", checked)
        }
        StudioSwitch {
            text: panel.tr("studio.music.defaultShuffle", null, "Lecture aléatoire par défaut (Shuffle)")
            enabled: panel.editable
            checked: panel.prefs.shuffle
            onToggled: panel.setSetting("shuffle", checked)
        }

        StudioSmallText {
            theme: panel.editorColors
            text: panel.tr("studio.music.passivePreviewNote", null, "L’aperçu Studio reste strictement passif : aucune lecture ni analyse audio ne démarre dans l’éditeur.")
        }
    }
}

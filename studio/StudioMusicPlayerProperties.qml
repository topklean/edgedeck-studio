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
    readonly property var editorColors: StudioPalette.forItem(panel)
    readonly property var selected: win ? win.selected : null
    readonly property var musicSvc: (win && win.service && win.service.musicService) ? win.service.musicService : null
    readonly property bool musicIndexing: !!(musicSvc && musicSvc.indexing)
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
        runLibraryConfigMutation("lib-config", ["add-folder", cleaned, primaryPath], "Dossier ajouté au profil : " + cleaned)
    }

    function removeSourceFolder(folderPath) {
        if (!folderPath) return
        runLibraryConfigMutation("lib-config", ["remove-folder", folderPath, primaryPath], "Dossier retiré du profil (fichiers locaux conservés).")
    }

    function removeDefaultMusicDir() {
        runLibraryConfigMutation("lib-config", ["set-default-dir", "false", primaryPath], "Dossier ~/Music retiré du profil (fichiers locaux conservés).")
    }

    function restoreDefaultMusicDir() {
        runLibraryConfigMutation("lib-config", ["set-default-dir", "true", primaryPath], "Dossier ~/Music réactivé pour ce profil.")
    }

    function addExcludedFolder(dirPath) {
        if (!dirPath) return
        runLibraryConfigMutation("lib-config", ["exclude-folder", dirPath, primaryPath], "Sous-dossier masqué pour ce profil (fichiers locaux conservés).")
    }

    function restoreExcludedFolder(dirPath) {
        if (!dirPath) return
        runLibraryConfigMutation("lib-config", ["restore-excluded", dirPath], "Dossier réaffiché.")
    }

    function clearExcludedFolders() {
        runLibraryConfigMutation("lib-config", ["clear-excluded"], "Tous les dossiers masqués ont été réaffichés.")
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

    Connections {
        target: panel.win ? panel.win.store : null
        function onMusicLibraryRevisionChanged() {
            if (panel._ignoreNextSync > 0) {
                panel._ignoreNextSync--
                return
            }
            if (panel.visible && panel.editable)
                panel.refreshPlaylists()
        }
    }

    onVisibleChanged: if (visible) refreshPlaylists()
    onSelectedChanged: if (visible) { pickerMessage = ""; refreshPlaylists() }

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
                    panel.pickerMessage = "Erreur configuration bibliothèque : " + (data.error || "erreur")
                }
            } else if (actionProc.mode === "pick-folder") {
                if (data.ok && data.path && panel.editable) {
                    actionProc.queuedAction = {
                        mode: "lib-config",
                        args: ["add-folder", data.path, panel.primaryPath],
                        msg: "Dossier ajouté au profil : " + data.path
                    }
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (actionProc.mode === "pick-exclude-folder") {
                if (data.ok && data.path && panel.editable) {
                    actionProc.queuedAction = {
                        mode: "lib-config",
                        args: ["exclude-folder", data.path, panel.primaryPath],
                        msg: "Sous-dossier masqué pour ce profil (fichiers locaux conservés)."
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
                    panel.pickerMessage = "Playlist importée : " + data.name + " (" + data.count + " pistes)"
                    if (data.playlistId) panel.setSetting("activePlaylist", data.playlistId)
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = "Import impossible : " + (data.error || "erreur")
                }
            } else if (actionProc.mode === "create") {
                if (data.ok) {
                    panel.pickerMessage = "Playlist créée : " + data.name + " (.m3u8)"
                    if (data.playlistId) panel.setSetting("activePlaylist", data.playlistId)
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = "Création impossible : " + (data.error || "nom invalide")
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
                    const msg = MusicLogic.formatAddFeedback(data.name || "", data.added, data.skippedDuplicates)
                    panel.pickerMessage = msg || (data.added + " piste(s) ajoutée(s) (" + data.count + " au total).")
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else {
                    panel.pickerMessage = "Ajout impossible : " + (data.error || "erreur")
                }
            } else if (actionProc.mode === "delete") {
                if (data.ok) {
                    panel.pickerMessage = "Playlist supprimée."
                    panel.managedPlaylists = panel.managedPlaylists.filter(p => p.id !== data.playlistId)
                    if (panel.prefs.activePlaylist === data.playlistId)
                        panel.setSetting("activePlaylist", "__folder__")
                    panel.refreshPlaylists()
                    panel.notifyDeckLibraryChanged()
                } else if (data.error) {
                    panel.pickerMessage = "Suppression impossible : " + data.error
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
                    panel.pickerMessage = "Erreur opération bibliothèque."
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
        title: "Bibliothèque et playlists"
        expanded: true
        Layout.fillWidth: true

        StudioFieldLabel { theme: panel.editorColors; text: "Dossiers sources du profil (fichiers locaux jamais supprimés)" }
        StudioSmallText {
            theme: panel.editorColors
            text: "Partagés par tous les lecteurs de musique de ce profil et conservés même si tu supprimes le widget."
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
                            ? (panel.musicSvc ? panel.musicSvc.indexStatusText : "Indexation en cours…")
                            : ("Index SQLite prêt" + (panel.musicSvc && panel.musicSvc.totalTracksCount > 0 ? (" · " + panel.musicSvc.totalTracksCount + " pistes") : ""))
                        color: panel.musicIndexing ? panel.editorColors.accent : panel.editorColors.text
                        font.pixelSize: 11
                        font.bold: panel.musicIndexing
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    StudioButton {
                        id: studioReindexBtn
                        visible: !panel.musicIndexing
                        text: "Ré-indexer"
                        enabled: panel.editable && !!panel.musicSvc
                        onClicked: if (panel.musicSvc) panel.musicSvc.rescanLibrary()
                    }
                    StudioButton {
                        id: studioStopIndexBtn
                        visible: panel.musicIndexing
                        text: "Stop"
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
                    text: "Dossier : " + (panel.musicSvc ? panel.musicSvc.indexCurrentFolder : "")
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
                        text: "Enlever"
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
                    text: "Dossier Musique par défaut (~/Music)"
                    color: panel.editorColors.text
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                StudioButton {
                    text: "Enlever"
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
                    text: "Aucun dossier source (seules tes playlists .m3u8 sont actives)."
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
                placeholderText: "Ajouter un chemin de dossier ou fichier playlist…"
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
                text: "Ajouter"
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
                text: "+ Ajouter un dossier…"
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
                text: "Importer playlist…"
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
                    text: "Sous-dossiers masqués (" + panel.excludedFolders.length + ")"
                }
                StudioButton {
                    text: "Masquer…"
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
                    text: "Tout réafficher"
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
                        text: "Réafficher"
                        enabled: panel.editable && !panel.busy
                        onClicked: panel.restoreExcludedFolder(modelData)
                    }
                }
            }
        }

        StudioFieldLabel { theme: panel.editorColors; text: "Créer une playlist standard (.m3u8)" }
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
                placeholderText: "Nom de la playlist…"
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
                text: "Créer"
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
            StudioFieldLabel { theme: panel.editorColors; text: "Playlists gérées (.m3u8)" }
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
                        text: "+ Pistes"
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
                        text: "Suppr."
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
            text: "Formats audio : MP3, WAV, FLAC, ALAC/M4A, OGG, OPUS, AIFF, WavPack, APE, AAC, WMA… Playlists standard : M3U, M3U8, PLS, XSPF."
        }
    }

    StudioFold {
        title: "Waveform et lecture"
        expanded: true
        Layout.fillWidth: true

        StudioFieldLabel { theme: panel.editorColors; text: "Mode du waveform" }
        StudioComboBox {
            id: waveModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: MusicLogic.WAVEFORM_MODES.map(m => m.label)
            readonly property var ids: MusicLogic.WAVEFORM_MODES.map(m => m.id)
            Binding {
                target: waveModeCombo
                property: "currentIndex"
                value: Math.max(0, waveModeCombo.ids.indexOf(panel.prefs.waveformMode))
            }
            onActivated: panel.setSetting("waveformMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: "Style visuel du waveform" }
        StudioComboBox {
            id: waveStyleCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: MusicLogic.WAVEFORM_STYLES.map(s => s.label)
            readonly property var ids: MusicLogic.WAVEFORM_STYLES.map(s => s.id)
            Binding {
                target: waveStyleCombo
                property: "currentIndex"
                value: Math.max(0, waveStyleCombo.ids.indexOf(panel.prefs.waveformStyle))
            }
            onActivated: panel.setSetting("waveformStyle", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: "Affichage par défaut" }
        StudioComboBox {
            id: viewModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: MusicLogic.VIEW_MODES.map(m => m.label)
            readonly property var ids: MusicLogic.VIEW_MODES.map(m => m.id)
            Binding {
                target: viewModeCombo
                property: "currentIndex"
                value: Math.max(0, viewModeCombo.ids.indexOf(panel.prefs.viewMode))
            }
            onActivated: panel.setSetting("viewMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: "Tri des pistes (réversible)" }
        StudioComboBox {
            id: sortModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: MusicLogic.SORT_MODES.map(s => s.label)
            readonly property var ids: MusicLogic.SORT_MODES.map(s => s.id)
            Binding {
                target: sortModeCombo
                property: "currentIndex"
                value: Math.max(0, sortModeCombo.ids.indexOf(panel.prefs.sortMode))
            }
            onActivated: panel.setSetting("sortMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: "Répétition par défaut" }
        StudioComboBox {
            id: repeatCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: MusicLogic.REPEAT_MODES.map(r => r.label)
            readonly property var ids: MusicLogic.REPEAT_MODES.map(r => r.id)
            Binding {
                target: repeatCombo
                property: "currentIndex"
                value: Math.max(0, repeatCombo.ids.indexOf(panel.prefs.repeatMode))
            }
            onActivated: panel.setSetting("repeatMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: "Volume initial : " + panel.prefs.volume + " %" }
        StudioSlider {
            Layout.fillWidth: true
            from: 0; to: 100; stepSize: 1
            enabled: panel.editable
            value: panel.prefs.volume
            onMoved: panel.setSetting("volume", Math.round(value))
        }

        StudioSwitch {
            text: "Continuer la lecture hors page"
            enabled: panel.editable
            checked: panel.prefs.continueOffPage
            onToggled: panel.setSetting("continueOffPage", checked)
        }
        StudioSwitch {
            id: resumeSessionSwitch
            text: "Reprendre la session précédente (piste, position, file)"
            enabled: panel.editable
            checked: panel.prefs.resumeSession
            onToggled: panel.setSetting("resumeSession", checked)
        }
        StudioSwitch {
            text: "Afficher le panneau playlists (mode large)"
            enabled: panel.editable
            checked: panel.prefs.showPlaylist
            onToggled: panel.setSetting("showPlaylist", checked)
        }
        StudioSwitch {
            text: "Afficher les badges de format (FLAC, WAV, MP3…)"
            enabled: panel.editable
            checked: panel.prefs.showFormatBadge
            onToggled: panel.setSetting("showFormatBadge", checked)
        }
        StudioSwitch {
            text: "Lecture aléatoire par défaut (Shuffle)"
            enabled: panel.editable
            checked: panel.prefs.shuffle
            onToggled: panel.setSetting("shuffle", checked)
        }

        StudioSmallText {
            theme: panel.editorColors
            text: "L’aperçu Studio reste strictement passif : aucune lecture ni analyse audio ne démarre dans l’éditeur."
        }
    }
}

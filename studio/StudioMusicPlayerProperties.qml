import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "StudioPalette.js" as StudioPalette
import "../widgets/MusicPlayer.js" as MusicLogic
import "../modules/music" as MusicMod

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
    property bool _rpcBusy: false
    readonly property bool busy: _rpcBusy || pickerProc.running
    property int _ignoreNextSync: 0

    Layout.fillWidth: true
    spacing: 8

    function setSetting(key, value) {
        if (!editable) return
        win.store.setPluginSetting(selected.wid, MusicLogic.contract, key, value)
    }

    function runLibraryConfigMutation(mode, args, successMsg) {
        if (!editable || _rpcBusy || !musicSvc || !Array.isArray(args) || args.length === 0) return
        pickerMessage = ""
        _rpcBusy = true
        const cmd = String(args[0])
        const rest = args.slice(1)
        const msg = successMsg || ""
        musicSvc.callBackend(cmd, rest, null, function(data) {
            panel._rpcBusy = false
            if (data && data.ok && data.config) {
                panel.libraryConfig = data.config
                if (msg) panel.pickerMessage = msg
                panel.refreshPlaylists()
                panel.notifyDeckLibraryChanged()
            } else {
                const err = (data && data.error) ? data.error : panel.tr("studio.music.genericError", null, "erreur")
                panel.pickerMessage = panel.tr("studio.music.libConfigError", { error: err }, "Erreur configuration bibliothèque : " + err)
            }
        })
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
        if (!visible || !editable || !musicSvc) return
        musicSvc.callBackendLatest("studio-list", "list", [primaryPath, "--fast"], null, function(data) {
            if (data && data.ok && Array.isArray(data.playlists)) {
                panel.managedPlaylists = data.playlists.filter(p => p.kind === "managed")
                if (data.libraryConfig && typeof data.libraryConfig === "object")
                    panel.libraryConfig = data.libraryConfig
            }
        })
    }

    function refreshEnrichStatus() {
        if (!visible || !editable || !musicSvc) return
        musicSvc.callBackendLatest("studio-enrich-status", "enrich-status", [], null, function(data) {
            if (data && data.ok) {
                if (data.config) panel.enrichConfig = data.config
                if (data.stats) panel.enrichStats = data.stats
            }
        })
    }

    function saveEnrichConfigPatch(patch, feedbackText) {
        if (!editable || !musicSvc) return
        enrichMessage = ""
        const msg = feedbackText || ""
        musicSvc.callBackend("enrich-save-config", [], patch || {}, function(data) {
            if (data && data.ok && data.config) {
                panel.enrichConfig = data.config
                if (msg) panel.enrichMessage = msg
            } else if (data && data.error) {
                panel.enrichMessage = "Erreur enregistrement : " + data.error
            }
        })
    }

    function resetEnrichCacheAction() {
        if (!editable || !musicSvc) return
        enrichMessage = ""
        musicSvc.callBackend("enrich-reset-cache", [], null, function(data) {
            if (data && data.ok) {
                panel.enrichMessage = panel.tr("studio.music.cacheCleared", { count: data.clearedCache || 0 }, "Cache d’échecs vidé (" + (data.clearedCache || 0) + " entrée(s)).")
                panel.refreshEnrichStatus()
            }
        })
    }

    function _runImportPlaylist(filePath) {
        if (!editable || _rpcBusy || !musicSvc || !filePath) return
        _rpcBusy = true
        musicSvc.callBackend("import", [filePath], null, function(data) {
            panel._rpcBusy = false
            if (data && data.ok) {
                panel.pickerMessage = panel.tr("studio.music.playlistImported", { name: data.name, count: data.count }, "Playlist importée : " + data.name + " (" + data.count + " pistes)")
                if (data.playlistId) panel.setSetting("activePlaylist", data.playlistId)
                panel.refreshPlaylists()
                panel.notifyDeckLibraryChanged()
            } else {
                const err = (data && data.error) ? data.error : panel.tr("studio.music.genericError", null, "erreur")
                panel.pickerMessage = panel.tr("studio.music.importFailed", { error: err }, "Import impossible : " + err)
            }
        })
    }

    function _runCreatePlaylist(name) {
        if (!editable || _rpcBusy || !musicSvc || !name) return
        _rpcBusy = true
        musicSvc.callBackend("create", [name], null, function(data) {
            panel._rpcBusy = false
            if (data && data.ok) {
                panel.pickerMessage = panel.tr("studio.music.playlistCreated", { name: data.name }, "Playlist créée : " + data.name + " (.m3u8)")
                if (data.playlistId) panel.setSetting("activePlaylist", data.playlistId)
                panel.refreshPlaylists()
                panel.notifyDeckLibraryChanged()
            } else {
                const err = (data && data.error) ? data.error : panel.tr("studio.music.invalidName", null, "nom invalide")
                panel.pickerMessage = panel.tr("studio.music.createFailed", { error: err }, "Création impossible : " + err)
            }
        })
    }

    function _runAddTracks(playlistId, paths) {
        if (!editable || _rpcBusy || !musicSvc || !playlistId || !Array.isArray(paths) || paths.length === 0) return
        _rpcBusy = true
        musicSvc.callBackend("add-tracks", [playlistId], { paths: paths }, function(data) {
            panel._rpcBusy = false
            if (data && data.ok) {
                const msg = MusicLogic.formatAddFeedback(data.name || "", data.added, data.skippedDuplicates, panel.i18n)
                panel.pickerMessage = msg || panel.tr("studio.music.tracksAddedSummary", { added: data.added, total: data.count }, data.added + " piste(s) ajoutée(s) (" + data.count + " au total).")
                panel.refreshPlaylists()
                panel.notifyDeckLibraryChanged()
            } else {
                const err = (data && data.error) ? data.error : panel.tr("studio.music.genericError", null, "erreur")
                panel.pickerMessage = panel.tr("studio.music.addFailed", { error: err }, "Ajout impossible : " + err)
            }
        })
    }

    function _runDeletePlaylist(playlistId) {
        if (!editable || _rpcBusy || !musicSvc || !playlistId) return
        _rpcBusy = true
        musicSvc.callBackend("delete", [playlistId], null, function(data) {
            panel._rpcBusy = false
            if (data && data.ok) {
                panel.pickerMessage = panel.tr("studio.music.playlistDeleted", null, "Playlist supprimée.")
                panel.managedPlaylists = panel.managedPlaylists.filter(p => p.id !== data.playlistId)
                if (panel.prefs.activePlaylist === data.playlistId)
                    panel.setSetting("activePlaylist", "__folder__")
                panel.refreshPlaylists()
                panel.notifyDeckLibraryChanged()
            } else if (data && data.error) {
                panel.pickerMessage = panel.tr("studio.music.deleteFailed", { error: data.error }, "Suppression impossible : " + data.error)
            }
        })
    }

    function _launchPicker(mode, cmd, startDir, targetPlId) {
        if (!editable || busy || pickerProc.running) return
        pickerMessage = ""
        const fb = (win && win.service && win.service.fileBrowser) ? win.service.fileBrowser : null
        if (fb && typeof fb.open === "function") {
            const plId = targetPlId || ""
            let opts = { target: "studio", startDir: startDir || "" }
            if (mode === "pick-folder") {
                opts.mode = "folder"
                opts.title = tr("studio.music.pickFolderTitle", null, "Ajouter un dossier musical")
                opts.thumbnails = false
                opts.contextKey = "music_folder"
            } else if (mode === "pick-exclude-folder") {
                opts.mode = "folder"
                opts.title = tr("studio.music.pickExcludeFolderTitle", null, "Masquer un sous-dossier")
                opts.thumbnails = false
                opts.contextKey = "music_exclude"
            } else if (mode === "pick-playlist") {
                opts.mode = "file"
                opts.title = tr("studio.music.pickPlaylistTitle", null, "Importer une playlist")
                opts.extensions = [".m3u", ".m3u8", ".pls", ".xspf"]
                opts.thumbnails = false
                opts.contextKey = "music_playlist"
            } else if (mode === "pick-files") {
                opts.mode = "files"
                opts.title = tr("studio.music.pickAudioFilesTitle", null, "Ajouter des pistes audio")
                opts.extensions = [".mp3", ".wav", ".flac", ".alac", ".m4a", ".aac", ".ogg", ".oga", ".opus", ".aiff", ".aif", ".wv", ".ape", ".wma", ".dsf", ".dff"]
                opts.thumbnails = false
                opts.contextKey = "music_audio_files"
            }
            fb.open(opts, function(paths) {
                if (!Array.isArray(paths) || paths.length === 0) return
                if (mode === "pick-folder" && panel.editable) {
                    panel.runLibraryConfigMutation(
                        "lib-config",
                        ["add-folder", paths[0], panel.primaryPath],
                        panel.tr("studio.music.folderAdded", { path: paths[0] }, "Dossier ajouté au profil : " + paths[0])
                    )
                } else if (mode === "pick-exclude-folder" && panel.editable) {
                    panel.runLibraryConfigMutation(
                        "lib-config",
                        ["exclude-folder", paths[0], panel.primaryPath],
                        panel.tr("studio.music.subfolderHidden", null, "Sous-dossier masqué pour ce profil (fichiers locaux conservés).")
                    )
                } else if (mode === "pick-playlist") {
                    panel._runImportPlaylist(paths[0])
                } else if (mode === "pick-files" && plId) {
                    panel._runAddTracks(plId, paths)
                }
            })
            return
        }
        pickerProc.mode = mode
        pickerProc.targetPlaylistId = targetPlId || ""
        pickerProc.command = ["python3", backendScript, cmd, startDir || ""]
        pickerProc.running = true
    }

    function _launchBackdropImagePicker() {
        if (!editable || busy || pickerProc.running) return
        pickerMessage = ""
        const fb = (win && win.service && win.service.fileBrowser) ? win.service.fileBrowser : null
        if (fb && typeof fb.open === "function") {
            const cur = panel.prefs.backdropImage || ""
            const slash = cur.lastIndexOf("/")
            fb.open({
                target: "studio",
                mode: "file",
                title: tr("studio.music.pickBackdropImageTitle", null, "Choisir une image de fond"),
                startDir: slash > 0 ? cur.slice(0, slash) : "",
                extensions: [".png", ".jpg", ".jpeg", ".webp", ".svg"],
                thumbnails: true,
                contextKey: "music_backdrop"
            }, function(paths) {
                if (Array.isArray(paths) && paths.length > 0 && paths[0] && panel.editable)
                    panel.setSetting("backdropImage", paths[0])
            })
            return
        }
        pickerProc.mode = "pick-backdrop-image"
        pickerProc.targetPlaylistId = ""
        pickerProc.command = ["python3", Quickshell.shellDir + "/backend/pick_image.py", "--allow-svg"]
        pickerProc.running = true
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

    // Dedicated short-lived Process ONLY for blocking native OS file/folder pickers.
    // All library queries, config mutations, playlist CRUD and enrichment go through MusicService's persistent worker.
    Process {
        id: pickerProc
        property string buffer: ""
        property bool handled: false
        property string mode: ""
        property string targetPlaylistId: ""
        stdout: SplitParser {
            onRead: line => {
                pickerProc.buffer += line + "\n"
                pickerProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            if (running) { buffer = ""; handled = false }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (data && typeof data === "object" && ("ok" in data || "cancelled" in data)) {
                    handled = true
                    applyPickerResult(data)
                }
            } catch (e) {}
        }
        function applyPickerResult(data) {
            if (pickerProc.mode === "pick-folder") {
                if (data.ok && data.path && panel.editable) {
                    panel.runLibraryConfigMutation(
                        "lib-config",
                        ["add-folder", data.path, panel.primaryPath],
                        panel.tr("studio.music.folderAdded", { path: data.path }, "Dossier ajouté au profil : " + data.path)
                    )
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (pickerProc.mode === "pick-exclude-folder") {
                if (data.ok && data.path && panel.editable) {
                    panel.runLibraryConfigMutation(
                        "lib-config",
                        ["exclude-folder", data.path, panel.primaryPath],
                        panel.tr("studio.music.subfolderHidden", null, "Sous-dossier masqué pour ce profil (fichiers locaux conservés).")
                    )
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (pickerProc.mode === "pick-playlist") {
                if (data.ok && data.path) {
                    panel._runImportPlaylist(data.path)
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (pickerProc.mode === "pick-files") {
                if (data.ok && Array.isArray(data.paths) && data.paths.length > 0 && pickerProc.targetPlaylistId) {
                    panel._runAddTracks(pickerProc.targetPlaylistId, data.paths)
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            } else if (pickerProc.mode === "pick-backdrop-image") {
                if (data.ok && data.path && panel.editable) {
                    panel.setSetting("backdropImage", data.path)
                } else if (data.message) {
                    panel.pickerMessage = data.message
                }
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (!pickerProc.handled) {
                try {
                    const data = JSON.parse(pickerProc.buffer.trim() || "{}")
                    pickerProc.handled = true
                    pickerProc.applyPickerResult(data)
                } catch (e) {
                    panel.pickerMessage = panel.tr("studio.music.libraryOpError", null, "Erreur opération bibliothèque.")
                }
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
                onClicked: panel._launchPicker("pick-folder", "pick-folder", panel.pickerStartDir, "")
            }
            StudioButton {
                Layout.fillWidth: true
                text: panel.tr("studio.music.importPlaylist", null, "Importer playlist…")
                enabled: panel.editable && !panel.busy
                onClicked: panel._launchPicker("pick-playlist", "pick-playlist", panel.pickerStartDir, "")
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
                    onClicked: panel._launchPicker("pick-exclude-folder", "pick-folder", panel.pickerStartDir, "")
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
                    panel._runCreatePlaylist(n)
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
                        onClicked: panel._launchPicker("pick-files", "pick-files", panel.selected ? panel.selected.path : "", modelData.id)
                    }
                    StudioButton {
                        text: panel.tr("studio.music.deleteShort", null, "Suppr.")
                        enabled: panel.editable && !panel.busy
                        onClicked: panel._runDeletePlaylist(modelData.id)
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

    MusicMod.StudioMusicEnrichSection {
        id: enrichFold
        panel: panel
    }

    StudioFold {
        id: backdropFold
        title: panel.tr("studio.music.backdropFold", null, "Apparence & fond d’écran")
        expanded: true
        Layout.fillWidth: true

        readonly property bool usesCoverBlur: panel.prefs.backdropMode === "cover_blur"
        readonly property bool usesSolidOrGrad: panel.prefs.backdropMode === "solid" || panel.prefs.backdropMode === "gradient"
            || (usesCoverBlur && (panel.prefs.backdropFallback === "solid" || panel.prefs.backdropFallback === "gradient"))
        readonly property bool usesGradient: panel.prefs.backdropMode === "gradient"
            || (usesCoverBlur && panel.prefs.backdropFallback === "gradient")
        readonly property bool usesImage: panel.prefs.backdropMode === "image"
            || (usesCoverBlur && panel.prefs.backdropFallback === "image")
        readonly property bool usesPlasma: panel.prefs.backdropMode === "plasma"
            || (usesCoverBlur && panel.prefs.backdropFallback === "plasma")

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.backdropMode", null, "Fond d’écran") }
        StudioComboBox {
            id: backdropModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.BACKDROP_MODES.map(m => MusicLogic.backdropModeLabel(m.id, panel.i18n)) }
            readonly property var ids: MusicLogic.BACKDROP_MODES.map(m => m.id)
            Binding {
                target: backdropModeCombo
                property: "currentIndex"
                value: Math.max(0, backdropModeCombo.ids.indexOf(panel.prefs.backdropMode))
            }
            onActivated: panel.setSetting("backdropMode", ids[currentIndex])
        }

        StudioFieldLabel {
            visible: backdropFold.usesCoverBlur
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropFallback", null, "Fond de secours (si aucune jaquette)")
        }
        StudioComboBox {
            id: backdropFallbackCombo
            visible: backdropFold.usesCoverBlur
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.BACKDROP_FALLBACK_MODES.map(m => MusicLogic.backdropFallbackLabel(m.id, panel.i18n)) }
            readonly property var ids: MusicLogic.BACKDROP_FALLBACK_MODES.map(m => m.id)
            Binding {
                target: backdropFallbackCombo
                property: "currentIndex"
                value: Math.max(0, backdropFallbackCombo.ids.indexOf(panel.prefs.backdropFallback))
            }
            onActivated: panel.setSetting("backdropFallback", ids[currentIndex])
        }

        StudioFieldLabel {
            visible: backdropFold.usesCoverBlur
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropBlur", { blur: panel.prefs.backdropBlur }, "Intensité du flou : " + panel.prefs.backdropBlur + " %")
        }
        StudioSlider {
            id: backdropBlurSlider
            visible: backdropFold.usesCoverBlur
            Layout.fillWidth: true
            from: 0; to: 100; stepSize: 2
            enabled: panel.editable
            value: panel.prefs.backdropBlur
            onMoved: panel.setSetting("backdropBlur", Math.round(value))
        }

        StudioFieldLabel {
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropDim", { dim: panel.prefs.backdropDim }, "Voile de lisibilité : " + panel.prefs.backdropDim + " %")
        }
        StudioSlider {
            id: backdropDimSlider
            Layout.fillWidth: true
            from: 0; to: 85; stepSize: 1
            enabled: panel.editable
            value: panel.prefs.backdropDim
            onMoved: panel.setSetting("backdropDim", Math.round(value))
        }

        StudioFieldLabel {
            visible: backdropFold.usesSolidOrGrad
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropColor1", null, "Couleur principale (#RRGGBB, vide = thème)")
        }
        RowLayout {
            visible: backdropFold.usesSolidOrGrad
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 6
                color: panel.prefs.backdropColor1.length === 7 ? panel.prefs.backdropColor1 : panel.editorColors.bg
                border.width: musicCol1Mouse.containsMouse ? 2 : 1
                border.color: musicCol1Mouse.containsMouse ? panel.editorColors.accent : panel.editorColors.border
                MouseArea {
                    id: musicCol1Mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: panel.editable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: musicColorPicker.openFor("backdropColor1", panel.prefs.backdropColor1, panel.editorColors.bg, panel.tr("studio.music.backdropColor1", null, "Couleur principale"))
                }
            }
            StudioPropertyInput {
                id: backdropColor1Input
                Layout.fillWidth: true
                enabled: panel.editable
                placeholderText: "#0c1018"
                text: panel.prefs.backdropColor1
                onEditingFinished: {
                    const v = text.trim()
                    if (v === "" || /^#[0-9a-fA-F]{6}$/.test(v)) panel.setSetting("backdropColor1", v.toLowerCase())
                    else text = panel.prefs.backdropColor1
                }
            }
            StudioButton {
                visible: panel.prefs.backdropColor1.length > 0
                text: panel.tr("studio.music.resetColor", null, "Auto")
                enabled: panel.editable
                onClicked: panel.setSetting("backdropColor1", "")
            }
        }

        StudioFieldLabel {
            visible: backdropFold.usesGradient
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropColor2", null, "Couleur secondaire du dégradé (#RRGGBB)")
        }
        RowLayout {
            visible: backdropFold.usesGradient
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 6
                color: panel.prefs.backdropColor2.length === 7 ? panel.prefs.backdropColor2 : panel.editorColors.accent
                border.width: musicCol2Mouse.containsMouse ? 2 : 1
                border.color: musicCol2Mouse.containsMouse ? panel.editorColors.accent : panel.editorColors.border
                MouseArea {
                    id: musicCol2Mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: panel.editable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: musicColorPicker.openFor("backdropColor2", panel.prefs.backdropColor2, panel.editorColors.accent, panel.tr("studio.music.backdropColor2", null, "Couleur secondaire du dégradé"))
                }
            }
            StudioPropertyInput {
                id: backdropColor2Input
                Layout.fillWidth: true
                enabled: panel.editable
                placeholderText: "#2a1f4d"
                text: panel.prefs.backdropColor2
                onEditingFinished: {
                    const v = text.trim()
                    if (v === "" || /^#[0-9a-fA-F]{6}$/.test(v)) panel.setSetting("backdropColor2", v.toLowerCase())
                    else text = panel.prefs.backdropColor2
                }
            }
            StudioButton {
                visible: panel.prefs.backdropColor2.length > 0
                text: panel.tr("studio.music.resetColor", null, "Auto")
                enabled: panel.editable
                onClicked: panel.setSetting("backdropColor2", "")
            }
        }

        StudioFieldLabel {
            visible: backdropFold.usesImage
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropImage", null, "Image personnelle")
        }
        RowLayout {
            visible: backdropFold.usesImage
            Layout.fillWidth: true
            spacing: 6
            StudioButton {
                Layout.fillWidth: true
                text: panel.prefs.backdropImage.length > 0
                    ? panel.prefs.backdropImage.split("/").pop()
                    : panel.tr("studio.music.pickBackdropImage", null, "Choisir une image…")
                enabled: panel.editable && !panel.busy
                onClicked: panel._launchBackdropImagePicker()
            }
            StudioButton {
                visible: panel.prefs.backdropImage.length > 0
                text: panel.tr("studio.music.clearBackdropImage", null, "Effacer")
                enabled: panel.editable
                onClicked: panel.setSetting("backdropImage", "")
            }
        }

        StudioFieldLabel {
            visible: backdropFold.usesPlasma
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropAnimStyle", null, "Style d’animation du fond")
        }
        StudioComboBox {
            id: backdropAnimStyleCombo
            visible: backdropFold.usesPlasma
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.BACKDROP_ANIM_STYLES.map(s => MusicLogic.backdropAnimStyleLabel(s.id, panel.i18n)) }
            readonly property var ids: MusicLogic.BACKDROP_ANIM_STYLES.map(s => s.id)
            Binding {
                target: backdropAnimStyleCombo
                property: "currentIndex"
                value: Math.max(0, backdropAnimStyleCombo.ids.indexOf(panel.prefs.backdropAnimStyle))
            }
            onActivated: panel.setSetting("backdropAnimStyle", ids[currentIndex])
        }

        StudioFieldLabel {
            visible: backdropFold.usesPlasma
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropReactivity", { reactivity: panel.prefs.backdropReactivity }, "Réponse dynamique à la musique : " + panel.prefs.backdropReactivity + " %")
        }
        StudioSlider {
            id: backdropReactivitySlider
            visible: backdropFold.usesPlasma
            Layout.fillWidth: true
            from: 0; to: 200; stepSize: 10
            enabled: panel.editable
            value: panel.prefs.backdropReactivity
            onMoved: panel.setSetting("backdropReactivity", Math.round(value))
        }

        StudioFieldLabel {
            visible: backdropFold.usesPlasma
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropAnimSpeed", { speed: panel.prefs.backdropAnimSpeed }, "Vitesse de l’animation : " + panel.prefs.backdropAnimSpeed + " %")
        }
        StudioSlider {
            id: backdropSpeedSlider
            visible: backdropFold.usesPlasma
            Layout.fillWidth: true
            from: 20; to: 300; stepSize: 10
            enabled: panel.editable
            value: panel.prefs.backdropAnimSpeed
            onMoved: panel.setSetting("backdropAnimSpeed", Math.round(value))
        }

        StudioFieldLabel {
            visible: backdropFold.usesPlasma
            theme: panel.editorColors
            text: panel.tr("studio.music.backdropPlasmaPalette", null, "Palette du fond plasma animé")
        }
        StudioComboBox {
            id: backdropPlasmaCombo
            visible: backdropFold.usesPlasma
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.BACKDROP_PLASMA_PALETTES.map(p => MusicLogic.backdropPlasmaPaletteLabel(p.id, panel.i18n)) }
            readonly property var ids: MusicLogic.BACKDROP_PLASMA_PALETTES.map(p => p.id)
            Binding {
                target: backdropPlasmaCombo
                property: "currentIndex"
                value: Math.max(0, backdropPlasmaCombo.ids.indexOf(panel.prefs.backdropPlasmaPalette))
            }
            onActivated: panel.setSetting("backdropPlasmaPalette", ids[currentIndex])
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

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.playheadStyle", null, "Style du repère de lecture") }
        StudioComboBox {
            id: playheadStyleCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            model: { void panel.activeLocale; return MusicLogic.PLAYHEAD_STYLES.map(s => MusicLogic.playheadStyleLabel(s.id, panel.i18n)) }
            readonly property var ids: MusicLogic.PLAYHEAD_STYLES.map(s => s.id)
            Binding {
                target: playheadStyleCombo
                property: "currentIndex"
                value: Math.max(0, playheadStyleCombo.ids.indexOf(panel.prefs.playheadStyle))
            }
            onActivated: panel.setSetting("playheadStyle", ids[currentIndex])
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
            onActivated: {
                const mode = ids[currentIndex]
                panel.setSetting("viewMode", mode)
                if (panel.musicSvc) panel.musicSvc.setViewMode(mode)
            }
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
            onActivated: {
                const mode = ids[currentIndex]
                panel.setSetting("sortMode", mode)
                if (panel.musicSvc) panel.musicSvc.setSortMode(mode)
            }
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

        // Volume normalization (ReplayGain / EBU R128 LUFS — read-only, zero file writes)
        StudioSwitch {
            objectName: "musicVolumeNormSwitch"
            text: panel.tr("studio.music.volumeNormEnabled", null, "Harmoniser le volume (ReplayGain / LUFS)")
            enabled: panel.editable
            checked: !!panel.prefs.volumeNormEnabled
            onToggled: panel.setSetting("volumeNormEnabled", checked)
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !!panel.prefs.volumeNormEnabled
            spacing: 8
            StudioFieldLabel {
                theme: panel.editorColors
                text: panel.tr("studio.music.volumeNormMode", null, "Mode d’harmonisation")
                Layout.fillWidth: true
            }
            StudioComboBox {
                Layout.preferredWidth: 150
                popupZoom: panel.win ? panel.win.uiScale : 1
                enabled: panel.editable
                readonly property var modes: ["track", "album"]
                model: [
                    panel.tr("studio.music.volumeNormTrack", null, "Par piste"),
                    panel.tr("studio.music.volumeNormAlbum", null, "Par album")
                ]
                currentIndex: Math.max(0, modes.indexOf(String(panel.prefs.volumeNormMode || "track")))
                onActivated: idx => {
                    if (idx >= 0 && idx < modes.length) panel.setSetting("volumeNormMode", modes[idx])
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: !!panel.prefs.volumeNormEnabled
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                StudioFieldLabel {
                    theme: panel.editorColors
                    text: panel.tr("studio.music.volumeNormTarget", null, "Niveau cible (LUFS)")
                    Layout.fillWidth: true
                }
                Text {
                    text: String(panel.prefs.volumeNormTargetLufs !== undefined ? panel.prefs.volumeNormTargetLufs : -14) + " LUFS"
                    font.pixelSize: 12
                    font.bold: true
                    color: panel.editorColors.text
                    textFormat: Text.PlainText
                }
            }
            StudioSlider {
                Layout.fillWidth: true
                enabled: panel.editable
                from: -18
                to: -11
                stepSize: 1
                value: panel.prefs.volumeNormTargetLufs !== undefined ? panel.prefs.volumeNormTargetLufs : -14
                onMoved: panel.setSetting("volumeNormTargetLufs", Math.round(value))
            }
            StudioSmallText {
                theme: panel.editorColors
                text: panel.tr("studio.music.volumeNormNote", null, "Lecture seule : utilise les tags ReplayGain existants ou calcule le niveau EBU R128 en cache SQLite (aucune écriture sur tes fichiers audio).")
            }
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
            id: coverFlip3dSwitch
            text: panel.tr("studio.music.coverFlip3d", null, "Retournement 3D de la jaquette (toutes les 30 s)")
            enabled: panel.editable
            checked: panel.prefs.coverFlip3d
            onToggled: panel.setSetting("coverFlip3d", checked)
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

    StudioFold {
        title: panel.tr("studio.music.lyricsFold", null, "Paroles & Karaoké")
        expanded: false

        StudioSwitch {
            text: panel.tr("studio.music.lyricsOnlineOptIn", null, "Rechercher automatiquement les paroles en ligne (LRCLIB, sans clé API)")
            enabled: panel.editable
            checked: panel.prefs.lyricsOnlineEnabled
            onToggled: panel.setSetting("lyricsOnlineEnabled", checked)
        }
        StudioSwitch {
            text: panel.tr("studio.music.lyricsSaveSidecarLrc", null, "Enregistrer aussi un fichier .lrc à côté de la piste")
            enabled: panel.editable
            checked: panel.prefs.lyricsSaveSidecarLrc
            onToggled: panel.setSetting("lyricsSaveSidecarLrc", checked)
        }
        StudioSmallText {
            theme: panel.editorColors
            text: panel.tr("studio.music.lyricsReadOnlyNote", null, "Priorité : fichier .lrc local → tags audio embarqués (FLAC/MP3/M4A/Ogg) → LRCLIB (opt-in). Lecture seule : aucun fichier audio n’est jamais modifié.")
        }

        StudioFieldLabel {
            theme: panel.editorColors
            text: panel.tr("studio.music.lyricsDefaultMode", null, "Affichage par défaut des paroles")
        }
        StudioComboBox {
            Layout.fillWidth: true
            popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
            enabled: panel.editable
            model: [
                panel.tr("studio.music.lyricsModeOff", null, "Masqué (activer depuis le lecteur)"),
                panel.tr("studio.music.lyricsModePanel", null, "Panneau à droite de la pochette"),
                panel.tr("studio.music.lyricsModeKaraoke", null, "Mode Karaoké plein cadre")
            ]
            currentIndex: Math.max(0, ["off", "panel", "karaoke"].indexOf(panel.prefs.lyricsDefaultMode))
            onActivated: idx => panel.setSetting("lyricsDefaultMode", ["off", "panel", "karaoke"][idx] || "off")
        }

        StudioFieldLabel {
            theme: panel.editorColors
            text: panel.tr("studio.music.karaokeEngine", null, "Moteur Karaoké audio (réduction vocale)")
        }
        StudioComboBox {
            Layout.fillWidth: true
            popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
            enabled: panel.editable
            model: [
                panel.tr("studio.music.karaokeEngineDsp", null, "DSP rapide (ffmpeg · basses préservées)"),
                panel.tr("studio.music.karaokeEngineDemucs", null, "IA Demucs (si installé · repli DSP)")
            ]
            currentIndex: panel.prefs.karaokeAudioEngine === "demucs" ? 1 : 0
            onActivated: idx => panel.setSetting("karaokeAudioEngine", idx === 1 ? "demucs" : "dsp")
        }

        StudioButton {
            Layout.fillWidth: true
            enabled: !!panel.musicService && typeof panel.musicService.clearKaraokeCache === "function"
            text: panel.tr("studio.music.clearKaraokeCache", null, "Vider le cache audio Karaoké")
            onClicked: if (panel.musicService && panel.musicService.clearKaraokeCache) panel.musicService.clearKaraokeCache()
        }
    }

    StudioColorPickerPopup {
        id: musicColorPicker
        property string targetKey: ""
        popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
        i18n: panel.i18n
        function openFor(key, current, fallback, label) {
            targetKey = key
            openWithColor(current, { title: label, fallback: fallback, allowEmpty: true, resetLabel: panel.tr("studio.music.resetColor", null, "Auto") })
        }
        onColorPicked: hex => { if (targetKey) panel.setSetting(targetKey, hex) }
        onColorCleared: { if (targetKey) panel.setSetting(targetKey, "") }
    }
}

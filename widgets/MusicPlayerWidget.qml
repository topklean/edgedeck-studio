import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../core"
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../modules/music" as MusicMod
import "MusicPlayer.js" as MusicLogic

Design.EdgeSurface {
    id: root
    required property var theme
    property var audioRouting: null
    property var musicService: null
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        return i18n ? i18n.t(key, params, fallbackText) : (fallbackText !== undefined ? fallbackText : key)
    }
    function trn(baseKey, count, params, fallbackOne, fallbackOther) {
        void activeLocale
        if (i18n) return i18n.tn(baseKey, count, params)
        const fb = Number(count) === 1 ? fallbackOne : fallbackOther
        return fb.replace(/\{count\}/g, String(count))
    }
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

    readonly property bool liveBound: !preview && !!musicService
    readonly property bool liveServiceBound: !!musicService && (!preview || musicService.libraryLoaded || !!musicService.currentTrack)
    readonly property bool demoPreview: preview && !liveServiceBound
    readonly property bool chromeIndicatorsVisible: preview || !navigation || navigation.chromeIndicatorsVisible !== false
    readonly property var playlistDrawer: playlistDrawerItem
    readonly property var prefs: JSON.parse(MusicLogic.preferences(preferencesJson))
    readonly property color accentCol: theme.accent
    readonly property color surfaceCol: theme.surface
    readonly property color panelCol: theme.panel
    readonly property color borderCol: theme.border
    readonly property color textCol: theme.text
    readonly property string effectiveFolder: folderPath.length > 0 ? folderPath : defaultMusicDir

    // Local per-instance layout & transient UI interaction state
    readonly property bool wideLayout: width >= 560
    readonly property bool compactHeight: height < 190
    property real splitRatio: 0.56
    property bool libraryOpen: false
    property bool backdropMenuOpen: false
    property bool dockDragging: false
    property real _liveDockX: -1
    property real _liveDockY: -1
    property bool chromeAwake: true
    readonly property bool chromeActive: preview || libraryOpen || queuePanelOpen || backdropMenuOpen || coverPickerOpen || scrubbing || dockDragging || playlistDrawerItem.opened || chromeAwake
    function wakeChrome() {
        chromeAwake = true
        if (!preview) chromeIdleTimer.restart()
    }
    Timer {
        id: chromeIdleTimer
        interval: 4000
        repeat: false
        running: !root.preview && !root.libraryOpen && !root.queuePanelOpen && !root.backdropMenuOpen && !root.coverPickerOpen && !root.scrubbing && !root.dockDragging && !playlistDrawerItem.opened && root.chromeAwake
        onTriggered: root.chromeAwake = false
    }
    onCurrentTrackChanged: wakeChrome()
    onLibraryOpenChanged: {
        closeAllOverlays()
        wakeChrome()
    }
    function updateDockDrag(rawX, rawY, barW, barH) {
        const m = splitHost.dockMargin
        const maxX = Math.max(0, splitHost.width - barW - m * 2)
        const maxY = Math.max(0, splitHost.height - barH - m * 2)
        const clampedX = Math.max(m, Math.min(m + maxX, rawX))
        const clampedY = Math.max(m, Math.min(m + maxY, rawY))
        _liveDockX = maxX > 0 ? Math.round(((clampedX - m) / maxX) * 1000) / 1000 : 0.5
        _liveDockY = maxY > 0 ? Math.round(((clampedY - m) / maxY) * 1000) / 1000 : 1.0
    }
    function commitDockPosition() {
        if (preview) return
        if (liveBound) musicService.setDockPosition(_liveDockX, _liveDockY)
    }
    function resetDockPosition() {
        _liveDockX = -1
        _liveDockY = -1
        if (preview) return
        if (liveBound) musicService.setDockPosition(-1, -1)
    }
    readonly property string currentTitle: displayTitle
    readonly property string currentSubtitle: statusMessage.length > 0 ? statusMessage : displayArtist
    readonly property string currentFormatLabel: formatTag
    readonly property bool currentTrackLossless: !!(currentTrack && currentTrack.lossless)
    readonly property bool isCurrentFavorite: currentTrackIsFavorite
    readonly property string activePlaylistName: currentPlaylistName
    property string activeWaveformStyle: prefs.waveformStyle
    property string groupsLayout: prefs.groupsLayout
    property int contentZoom: prefs.contentZoom
    readonly property real zf: contentZoom / 100.0
    function zFont(base) { return Math.max(11, Math.round(base * zf)) }
    function zPx(base) { return Math.max(12, Math.round(base * zf)) }
    readonly property int trackRowHeight: zPx(46)
    readonly property int trackRowPitch: trackRowHeight + 3
    readonly property int groupListRowHeight: zPx(58)
    readonly property int groupListPitch: groupListRowHeight + 4

    property string searchQuery: ""
    property bool scrubbing: false
    property real scrubRatio: 0
    property bool queuePanelOpen: false
    property bool genrePickerOpen: false
    property bool coverPickerOpen: false
    readonly property bool coverPickerLoading: liveServiceBound ? musicService.coverCandidatesLoading : false
    readonly property bool coverPickerApplying: liveServiceBound ? musicService.coverApplying : false
    readonly property string coverPickerAlbum: liveServiceBound ? musicService.coverPickerAlbum : ""
    readonly property string coverPickerArtist: liveServiceBound ? musicService.coverPickerArtist : ""
    readonly property string coverPickerCurrentPath: liveServiceBound ? musicService.coverPickerCurrentPath : ""
    readonly property var coverLocalCandidates: liveServiceBound ? musicService.coverLocalCandidates : []
    readonly property var coverOnlineCandidates: liveServiceBound ? musicService.coverOnlineCandidates : []
    readonly property bool hdOnlyFilter: liveServiceBound ? musicService.hdOnlyFilter : false
    readonly property string genreFilter: liveServiceBound ? musicService.genreFilter : ""
    readonly property var availableGenres: liveServiceBound ? musicService.availableGenres : []
    function toggleHdFilterAction() {
        if (!liveBound) return
        musicService.setHdOnlyFilter(!musicService.hdOnlyFilter)
    }
    function setGenreFilterAction(genreName) {
        if (!liveBound) return
        musicService.setGenreFilter(genreName)
    }
    property var contextTrack: null
    property int contextTrackIndex: -1
    property bool creatingPlaylist: false
    property string confirmDeleteId: ""
    property string renamingPlaylistId: ""
    property bool addingTracksMode: false
    property string addSearchQuery: ""
    property bool targetPickerOpen: false
    property var pendingAddPaths: []
    property string pendingAddLabel: ""
    property int dragTrackFrom: -1
    property int dragTrackTo: -1
    property real dragPointerY: 0
    property string dragTrackTitle: ""
    readonly property bool trackDragActive: dragTrackFrom >= 0

    // Shared synchronized state from profile singleton MusicService (live read-only in preview when active, demo fallback when idle)
    readonly property var playlists: liveServiceBound ? musicService.playlists : []
    readonly property var managedPlaylists: liveServiceBound ? musicService.managedPlaylists : []
    readonly property string currentPlaylistId: liveServiceBound ? musicService.currentPlaylistId : ""
    readonly property string currentPlaylistName: liveServiceBound ? musicService.currentPlaylistName : ""
    readonly property bool currentPlaylistEditable: liveBound ? musicService.currentPlaylistEditable : false
    readonly property bool currentPlaylistIsSmart: liveServiceBound ? musicService.currentPlaylistIsSmart : false
    readonly property real currentPlaylistDuration: liveServiceBound ? musicService.currentPlaylistDuration : 0
    readonly property var tracks: liveServiceBound ? musicService.tracks : []
    readonly property int totalTracksCount: liveServiceBound ? musicService.totalTracksCount : (demoPreview ? MusicLogic.demoTracks().length : 0)
    readonly property int loadedTracksCount: liveServiceBound ? musicService.loadedTracksCount : tracks.length
    readonly property int tracksPagesRev: liveServiceBound ? musicService.tracksPagesRev : 0
    readonly property int tracksPageSize: liveServiceBound ? musicService.tracksPageSize : 300
    readonly property int tracksBaseOffset: liveServiceBound ? musicService.tracksBaseOffset : 0
    readonly property string tracksActiveLetter: liveServiceBound ? musicService.tracksActiveLetter : ""
    readonly property bool hasMoreTracks: liveServiceBound ? musicService.hasMoreTracks : false
    readonly property bool loadingTracksView: liveServiceBound ? musicService.loadingTracksView : false
    readonly property bool loadingMoreTracks: liveServiceBound ? musicService.loadingMoreTracks : false
    readonly property bool isIndexedPlaylist: liveServiceBound ? musicService.isIndexedPlaylist : false
    readonly property bool indexing: liveServiceBound ? (musicService.indexing || musicService.enriching) : false
    readonly property int indexPercent: liveServiceBound ? musicService.backgroundPercent : -1
    readonly property string indexShortBadge: liveServiceBound ? musicService.indexShortBadge : ""
    readonly property var indexedGroups: liveServiceBound ? musicService.indexedGroups : []
    readonly property int totalGroupsCount: liveServiceBound ? musicService.totalGroupsCount : 0
    readonly property int loadedGroupsCount: liveServiceBound ? musicService.loadedGroupsCount : indexedGroups.length
    readonly property int groupsPagesRev: liveServiceBound ? musicService.groupsPagesRev : 0
    readonly property int groupsPageSize: liveServiceBound ? musicService.groupsPageSize : 160
    readonly property int groupsBaseOffset: liveServiceBound ? musicService.groupsBaseOffset : 0
    readonly property string groupsActiveLetter: liveServiceBound ? musicService.groupsActiveLetter : ""
    readonly property bool hasMoreGroups: liveServiceBound ? musicService.hasMoreGroups : false
    readonly property bool loadingGroupsView: liveServiceBound ? musicService.loadingGroupsView : false
    readonly property bool loadingMoreGroups: liveServiceBound ? musicService.loadingMoreGroups : false
    readonly property bool loadingGroupDetail: liveServiceBound ? musicService.loadingGroupDetail : false
    readonly property bool viewReloadFrozen: !preview && (
        (viewMode === "tracks" && !addingTracksMode && loadingTracksView)
        || (viewMode !== "tracks" && !activeGroup && !addingTracksMode && loadingGroupsView)
        || (viewMode !== "tracks" && !!activeGroup && !addingTracksMode && loadingGroupDetail)
    )
    readonly property bool showAzRail: !preview && !addingTracksMode && !activeGroup && (
        (viewMode !== "tracks" && (isIndexedPlaylist ? totalGroupsCount > 8 : groupedCollections.length > 8))
        || (viewMode === "tracks" && (isIndexedPlaylist ? totalTracksCount > 20 : filteredTracks.length > 20))
    )
    readonly property int tracksListCount: {
        if (demoPreview) return filteredTracks.length
        if (addingTracksMode) return filteredLibraryTracks.length
        if (isIndexedPlaylist) return totalTracksCount
        return filteredTracks.length
    }
    readonly property int groupsGridCount: {
        if (demoPreview || !isIndexedPlaylist) return groupedCollections.length
        return totalGroupsCount
    }
    readonly property string activeWindowLetter: viewMode === "tracks" ? tracksActiveLetter : groupsActiveLetter
    property bool _restoringScroll: false
    property string _azDragLetter: ""
    readonly property var azLetters: ["#", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    readonly property var indexedGroupTracks: liveServiceBound ? musicService.indexedGroupTracks : []
    readonly property var libraryTracks: liveServiceBound ? musicService.libraryTracks : []
    readonly property var favoritesMap: liveServiceBound ? musicService.favoritesMap : ({})
    readonly property var playQueue: liveServiceBound ? musicService.playQueue : []
    readonly property var activeQueuedTrack: liveServiceBound ? musicService.activeQueuedTrack : null
    readonly property int currentIndex: liveServiceBound ? musicService.currentIndex : -1
    readonly property string sortMode: liveServiceBound ? musicService.sortMode : prefs.sortMode
    readonly property string viewMode: liveServiceBound ? musicService.viewMode : prefs.viewMode
    readonly property string selectedGroupKey: liveServiceBound ? musicService.selectedGroupKey : ""
    readonly property bool shuffle: liveServiceBound ? musicService.shuffle : prefs.shuffle
    readonly property string repeatMode: liveServiceBound ? musicService.repeatMode : prefs.repeatMode
    readonly property var shuffleOrder: liveServiceBound ? musicService.shuffleOrder : []
    readonly property real volumeLevel: liveServiceBound ? musicService.volumeLevel : (prefs.volume / 100.0)
    readonly property bool muted: liveServiceBound ? musicService.muted : false
    readonly property string statusMessage: liveServiceBound ? musicService.statusMessage : ""
    readonly property string feedbackMessage: liveServiceBound ? musicService.feedbackMessage : ""
    readonly property var waveformBars: liveServiceBound ? musicService.waveformBars : MusicLogic.demoWaveform(96)
    readonly property bool waveformLoading: liveServiceBound ? musicService.waveformLoading : false
    readonly property real livePhase: liveServiceBound ? musicService.livePhase : 0
    readonly property real liveLevel: liveServiceBound ? musicService.liveLevel : 0
    readonly property bool isPlaying: liveServiceBound ? musicService.isPlaying : false
    readonly property real durationMs: demoPreview ? 238000 : (liveServiceBound ? musicService.durationMs : 0)
    readonly property real positionMs: {
        if (demoPreview) return 91000
        if (scrubbing && durationMs > 0) return scrubRatio * durationMs
        return liveServiceBound ? musicService.positionMs : 0
    }
    readonly property real progressRatio: {
        if (scrubbing) return scrubRatio
        return durationMs > 0 ? Math.max(0, Math.min(1, positionMs / durationMs)) : 0
    }
    readonly property var currentTrack: demoPreview ? MusicLogic.demoTracks()[0] : (liveServiceBound ? musicService.currentTrack : null)
    readonly property string displayTitle: demoPreview ? "Midnight Pulse" : (liveServiceBound ? musicService.displayTitle : tr("music.noTrackLoaded", null, "Aucune piste chargée"))
    readonly property string displayArtist: demoPreview ? "EdgeDeck Audio · Playlist Studio" : (liveServiceBound ? musicService.displayArtist : tr("music.musicFolderFallback", null, "Dossier musical"))
    readonly property string formatTag: MusicLogic.formatTrackBadge(currentTrack)
    readonly property string currentCoverUrl: demoPreview ? "" : (liveServiceBound ? musicService.currentCoverUrl : "")
    readonly property string currentFullCoverUrl: demoPreview ? "" : (liveServiceBound ? (musicService.currentFullCoverUrl || musicService.currentCoverUrl) : "")
    readonly property string currentBackCoverUrl: demoPreview ? "" : (liveServiceBound ? (musicService.currentBackCoverUrl || "") : "")
    readonly property bool currentTrackIsFavorite: !preview && liveBound && musicService.currentTrackIsFavorite
    // Lyrics & Karaoke bindings (Lots 1 + 2 + 3)
    readonly property string lyricsMode: liveServiceBound ? musicService.lyricsMode : "off"
    readonly property bool lyricsLoading: liveServiceBound ? musicService.lyricsLoading : false
    readonly property bool lyricsAlbumFetching: liveServiceBound ? musicService.lyricsAlbumFetching : false
    readonly property string lyricsSource: liveServiceBound ? musicService.lyricsSource : ""
    readonly property string lyricsSyncedRaw: liveServiceBound ? musicService.lyricsSyncedRaw : ""
    readonly property string lyricsPlainRaw: liveServiceBound ? musicService.lyricsPlainRaw : ""
    readonly property var lyricsParsed: liveServiceBound ? musicService.lyricsParsed : ({ hasLyrics: false, synced: false, hasWordTiming: false, fileOffsetMs: 0, lines: [], plainLines: [] })
    readonly property int lyricsOffsetMs: liveServiceBound ? musicService.lyricsOffsetMs : 0
    readonly property bool vocalCutEnabled: liveServiceBound ? musicService.vocalCutEnabled : false
    readonly property bool vocalCutPreparing: liveServiceBound ? musicService.vocalCutPreparing : false

    function setLyricsMode(mode) { if (liveBound) musicService.setLyricsMode(mode) }
    function cycleLyricsMode() { if (liveBound) musicService.cycleLyricsMode() }
    function fetchLyricsOnline() { if (liveBound) musicService.loadLyricsForCurrentTrack(true) }
    function fetchAlbumLyrics() { if (liveBound) musicService.fetchAlbumLyrics() }
    function adjustLyricsOffset(deltaMs) { if (liveBound) musicService.adjustLyricsOffset(deltaMs) }
    function resetLyricsOffset() { if (liveBound) musicService.resetLyricsOffset() }
    function saveManualLyrics(text) { if (liveBound) musicService.saveManualLyrics(text) }
    function clearLyricsForCurrentTrack() { if (liveBound) musicService.clearLyricsForCurrentTrack() }
    function toggleVocalCut() { if (liveBound) musicService.toggleVocalCut() }
    function openImportLyricsDialog() {
        if (!liveBound || !service || !service.fileBrowser || typeof service.fileBrowser.open !== "function") return
        service.fileBrowser.open({
            target: "deck",
            mode: "file",
            title: tr("music.lyrics.importDialogTitle", null, "Importer un fichier de paroles (.lrc / .txt)"),
            contextKey: "music_lyrics",
            extensions: [".lrc", ".txt"],
            thumbnails: false
        }, function(paths) {
            if (Array.isArray(paths) && paths.length > 0 && paths[0]) {
                musicService.importLyricsFile(paths[0])
            }
        })
    }
    function _syncLyricsPrefsToService() {
        if (!liveBound) return
        musicService.lyricsOnlineEnabled = !!prefs.lyricsOnlineEnabled
        musicService.lyricsSaveSidecarLrc = !!prefs.lyricsSaveSidecarLrc
        musicService.karaokeAudioEngine = prefs.karaokeAudioEngine || "dsp"
    }
    readonly property var upNextInfo: {
        if (demoPreview) return MusicLogic.peekNextTrack(MusicLogic.demoTracks(), 0, "all", false, [], [])
        return liveServiceBound ? musicService.upNextInfo : null
    }
    readonly property string upNextText: {
        void activeLocale
        return MusicLogic.formatUpNext(upNextInfo, i18n)
    }

    readonly property bool canReorderTracks: !preview && !addingTracksMode && viewMode === "tracks" && !isIndexedPlaylist && !currentPlaylistIsSmart && searchQuery.length === 0 && !hdOnlyFilter && genreFilter.length === 0 && sortMode === "custom" && tracks.length > 1
    readonly property var currentTrackPathsSet: {
        const s = {}
        for (let i = 0; i < tracks.length; i++) {
            if (tracks[i] && tracks[i].path) s[tracks[i].path] = true
        }
        return s
    }
    readonly property var filteredLibraryTracks: MusicLogic.filterTracks(libraryTracks, addSearchQuery)
    readonly property var filteredTracks: {
        if (demoPreview) return MusicLogic.sortTracks(MusicLogic.filterTracks(MusicLogic.demoTracks(), "", hdOnlyFilter, genreFilter), sortMode)
        if (isIndexedPlaylist) return tracks
        return MusicLogic.sortTracks(MusicLogic.filterTracks(tracks, searchQuery, hdOnlyFilter, genreFilter), sortMode)
    }
    readonly property var groupedCollections: {
        if (demoPreview) {
            const src = MusicLogic.filterTracks(MusicLogic.demoTracks(), "", hdOnlyFilter, genreFilter)
            if (viewMode === "albums") return MusicLogic.groupTracksByAlbum(src, searchQuery)
            if (viewMode === "artists") return MusicLogic.groupTracksByArtist(src, searchQuery)
            if (viewMode === "folders") return MusicLogic.groupTracksByFolder(src, searchQuery)
            return []
        }
        if (isIndexedPlaylist && indexedGroups.length > 0) return indexedGroups
        const src = (hdOnlyFilter || genreFilter.length > 0)
            ? MusicLogic.filterTracks(tracks, "", hdOnlyFilter, genreFilter)
            : tracks
        if (viewMode === "albums") return MusicLogic.groupTracksByAlbum(src, searchQuery)
        if (viewMode === "artists") return MusicLogic.groupTracksByArtist(src, searchQuery)
        if (viewMode === "folders") return MusicLogic.groupTracksByFolder(src, searchQuery)
        return []
    }
    readonly property var activeGroup: {
        void(groupsPagesRev)
        if (viewMode === "tracks" || !selectedGroupKey) return null
        let g = null
        if (isIndexedPlaylist && liveServiceBound) {
            g = musicService.findCachedGroupByKey(selectedGroupKey)
        }
        if (!g) g = groupedCollections.find(item => item && item.key === selectedGroupKey) || null
        if (!g) return null
        if (isIndexedPlaylist && !g.tracks) {
            return Object.assign({}, g, { tracks: indexedGroupTracks })
        }
        return g
    }

    property bool _prefsInitialized: false
    property real _lastPrefSplitRatio: -1
    onPrefsChanged: {
        if (!_prefsInitialized || Math.abs(prefs.splitRatio - _lastPrefSplitRatio) > 0.0005) {
            splitRatio = prefs.splitRatio
            _lastPrefSplitRatio = prefs.splitRatio
        }
        _prefsInitialized = true
        activeWaveformStyle = prefs.waveformStyle
        groupsLayout = prefs.groupsLayout
        contentZoom = prefs.contentZoom
        _syncLyricsPrefsToService()
        if (nowPlayingView) nowPlayingView.requestWaveformPaint()
    }

    function toggleGroupsLayoutAction() {
        const next = groupsLayout === "list" ? "grid" : "list"
        groupsLayout = next
        if (!preview) settingRequested("groupsLayout", next)
        Qt.callLater(restoreScrollForCurrentView)
    }

    function stepContentZoomAction(delta) {
        const next = MusicLogic.stepContentZoom(contentZoom, delta)
        if (next === contentZoom) return
        contentZoom = next
        if (!preview) settingRequested("contentZoom", next)
    }

    function resetContentZoomAction() {
        if (contentZoom === 100) return
        contentZoom = 100
        if (!preview) settingRequested("contentZoom", 100)
    }

    color: frameless ? theme.panel : Tokens.widgetFill(theme, theme.panel, false)
    border.color: "transparent"
    border.width: 0
    radius: frameless ? Tokens.widgetRadius : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    clip: true

    function currentTracksScrollKey() {
        return "tracks|" + (currentPlaylistId || "__folder__") + "|" + (searchQuery || "") + "|" + (sortMode || "custom")
    }
    function currentGroupsScrollKey() {
        return "groups|" + (currentPlaylistId || "__folder__") + "|" + (searchQuery || "") + "|" + (viewMode || "albums")
    }
    function currentDetailScrollKey() {
        return "detail|" + (viewMode || "albums") + "|" + (selectedGroupKey || "")
    }

    function resolveTrackAt(idx) {
        if (demoPreview) return (idx >= 0 && idx < filteredTracks.length) ? filteredTracks[idx] : ({})
        if (addingTracksMode) return (idx >= 0 && idx < filteredLibraryTracks.length) ? filteredLibraryTracks[idx] : ({})
        if (isIndexedPlaylist && liveServiceBound) return musicService.trackAt(idx) || ({})
        return (idx >= 0 && idx < filteredTracks.length) ? filteredTracks[idx] : ({})
    }

    function resolveGroupAt(idx) {
        if (demoPreview || !isIndexedPlaylist) return (idx >= 0 && idx < groupedCollections.length) ? groupedCollections[idx] : ({})
        if (liveServiceBound) return musicService.groupAt(idx) || ({})
        return ({})
    }

    function ensureTrackForIndex(idx) {
        if (preview || addingTracksMode || !isIndexedPlaylist || !liveBound || idx < 0) return
        musicService.ensureTrackPage(Math.floor(idx / tracksPageSize))
    }

    function ensureGroupForIndex(idx) {
        if (preview || !isIndexedPlaylist || !liveBound || idx < 0) return
        musicService.ensureGroupPage(Math.floor(idx / groupsPageSize))
    }

    function isGroupCurrent(groupObj) {
        if (demoPreview || !groupObj || !currentTrack || !currentTrack.path) return false
        const trackPath = String(currentTrack.path || "")
        const trackDir = MusicLogic.parentFolderPath(trackPath).toLowerCase()
        const gDir = String(groupObj.folderPath || "").replace(/\/+$/, "").toLowerCase()
        const mode = groupObj.mode || viewMode
        if (mode === "folders")
            return gDir.length > 0 && trackDir === gDir
        if (gDir.length > 0 && (trackDir === gDir || trackDir.indexOf(gDir + "/") === 0))
            return true
        const norm = s => String(s || "").normalize("NFKD").replace(/[\u0300-\u036f]/g, "").trim().toLowerCase()
        if (mode === "artists") {
            const curArt = norm(currentTrack.albumArtist || currentTrack.artist || "")
            if (curArt && groupObj.key === ("art:" + curArt)) return true
            if (curArt && norm(groupObj.title || "") === curArt) return true
            return false
        }
        const curAlb = norm(currentTrack.album || "")
        if (curAlb && groupObj.key === ("alb:" + curAlb)) return true
        if (curAlb && norm(groupObj.title || "") === curAlb) return true
        return false
    }

    function ensureVisibleTracksLoaded() {
        if (preview || addingTracksMode || !isIndexedPlaylist || !liveBound || totalTracksCount <= 0) return
        const topIdx = Math.max(0, Math.floor(trackList.contentY / root.trackRowPitch))
        const botIdx = Math.min(totalTracksCount - 1, Math.floor((trackList.contentY + trackList.height) / root.trackRowPitch) + 12)
        musicService.ensureTrackPage(Math.floor(topIdx / tracksPageSize))
        musicService.ensureTrackPage(Math.floor(botIdx / tracksPageSize))
    }

    function ensureVisibleGroupsLoaded() {
        if (preview || !isIndexedPlaylist || !liveBound || totalGroupsCount <= 0) return
        if (groupsLayout === "list") {
            if (!albumFolderListView) return
            const topIdx = Math.max(0, Math.floor(albumFolderListView.contentY / root.groupListPitch))
            const botIdx = Math.min(totalGroupsCount - 1, Math.floor((albumFolderListView.contentY + albumFolderListView.height) / root.groupListPitch) + 10)
            musicService.ensureGroupPage(Math.floor(topIdx / groupsPageSize))
            musicService.ensureGroupPage(Math.floor(botIdx / groupsPageSize))
            return
        }
        if (!albumFolderGrid || albumFolderGrid.cellHeight <= 0) return
        const cols = Math.max(1, albumFolderGrid.cols)
        const topRow = Math.max(0, Math.floor(albumFolderGrid.contentY / albumFolderGrid.cellHeight))
        const botRow = Math.floor((albumFolderGrid.contentY + albumFolderGrid.height) / albumFolderGrid.cellHeight) + 2
        const topIdx = Math.min(totalGroupsCount - 1, topRow * cols)
        const botIdx = Math.min(totalGroupsCount - 1, botRow * cols)
        musicService.ensureGroupPage(Math.floor(topIdx / groupsPageSize))
        musicService.ensureGroupPage(Math.floor(botIdx / groupsPageSize))
    }

    function restoreScrollForCurrentView() {
        if (preview || !liveBound) return
        _restoringScroll = true
        if (viewMode === "tracks" && !addingTracksMode) {
            const saved = musicService.getScrollPosition(currentTracksScrollKey())
            const maxY = Math.max(0, trackList.contentHeight - trackList.height)
            trackList.contentY = Math.min(saved, maxY)
            ensureVisibleTracksLoaded()
        } else if (viewMode !== "tracks" && !activeGroup) {
            const saved = musicService.getScrollPosition(currentGroupsScrollKey())
            if (groupsLayout === "list" && albumFolderListView) {
                const maxY = Math.max(0, albumFolderListView.contentHeight - albumFolderListView.height)
                albumFolderListView.contentY = Math.min(saved, maxY)
            } else if (albumFolderGrid) {
                const maxY = Math.max(0, albumFolderGrid.contentHeight - albumFolderGrid.height)
                albumFolderGrid.contentY = Math.min(saved, maxY)
            }
            ensureVisibleGroupsLoaded()
        } else if (activeGroup && groupDetailView.trackList) {
            const saved = musicService.getScrollPosition(currentDetailScrollKey())
            const maxY = Math.max(0, groupDetailView.trackList.contentHeight - groupDetailView.trackList.height)
            groupDetailView.trackList.contentY = Math.min(saved, maxY)
        }
        _restoringScroll = false
    }

    function jumpToLetterAction(letter) {
        const ch = String(letter || "").trim().toUpperCase()
        if (!ch || preview) return
        if (isIndexedPlaylist && liveBound) {
            musicService.jumpToLetter(ch)
            return
        }
        // Local in-memory jump for non-indexed playlists
        const norm = s => String(s || "").normalize("NFKD").replace(/[\u0300-\u036f]/g, "").trim().toUpperCase()
        if (viewMode === "tracks") {
            const arr = filteredTracks
            if (!Array.isArray(arr) || arr.length === 0) return
            let idx = 0
            if (ch !== "#") {
                idx = arr.findIndex(t => {
                    const key = sortMode === "artist" ? norm(t.artist) : (sortMode === "album" ? norm(t.album) : norm(t.title || t.fileName))
                    return key >= ch
                })
                if (idx < 0) idx = arr.length - 1
            }
            trackList.positionViewAtIndex(idx, ListView.Beginning)
        } else {
            const arr = groupedCollections
            if (!Array.isArray(arr) || arr.length === 0) return
            let idx = 0
            if (ch !== "#") {
                idx = arr.findIndex(g => norm(g.title) >= ch)
                if (idx < 0) idx = arr.length - 1
            }
            if (groupsLayout === "list") albumFolderListView.positionViewAtIndex(idx, ListView.Beginning)
            else albumFolderGrid.positionViewAtIndex(idx, GridView.Beginning)
        }
    }

    onViewModeChanged: Qt.callLater(restoreScrollForCurrentView)
    onSelectedGroupKeyChanged: Qt.callLater(restoreScrollForCurrentView)

    // Live waveform repaint (works in both Deck and live read-only Studio preview)
    Connections {
        target: root.liveServiceBound ? root.musicService : null
        function onWaveformFrameTick() { if (nowPlayingView) nowPlayingView.requestWaveformPaint() }
    }

    // Synchronize bidirectional virtual paging, A-Z jumps & active track scroll
    Connections {
        target: root.liveBound ? root.musicService : null
        function onTrackFocusRequested() { Qt.callLater(root.scrollToActiveTrack) }
        function onCurrentIndexChanged() { Qt.callLater(root.scrollToActiveTrack) }
        function onTracksModelReset() { Qt.callLater(root.restoreScrollForCurrentView) }
        function onGroupsModelReset() { Qt.callLater(root.restoreScrollForCurrentView) }
        function onJumpTracksToIndex(targetIndex) {
            if (root.viewMode !== "tracks" || root.addingTracksMode || targetIndex < 0) return
            Qt.callLater(() => {
                root._restoringScroll = true
                trackList.positionViewAtIndex(Math.min(targetIndex, Math.max(0, trackList.count - 1)), ListView.Beginning)
                root.musicService.saveScrollPosition(root.currentTracksScrollKey(), trackList.contentY)
                root._restoringScroll = false
                root.ensureVisibleTracksLoaded()
                // Pre-warm previous page when landing near top of a page so scrolling up is instant
                const p = Math.floor(targetIndex / root.tracksPageSize)
                if (p > 0 && (targetIndex % root.tracksPageSize) < 40) root.musicService.ensureTrackPage(p - 1)
            })
        }
        function onJumpGroupsToIndex(targetIndex) {
            if (root.viewMode === "tracks" || root.activeGroup || targetIndex < 0) return
            Qt.callLater(() => {
                root._restoringScroll = true
                if (root.groupsLayout === "list" && albumFolderListView) {
                    albumFolderListView.positionViewAtIndex(Math.min(targetIndex, Math.max(0, albumFolderListView.count - 1)), ListView.Beginning)
                    root.musicService.saveScrollPosition(root.currentGroupsScrollKey(), albumFolderListView.contentY)
                } else {
                    albumFolderGrid.positionViewAtIndex(Math.min(targetIndex, Math.max(0, albumFolderGrid.count - 1)), GridView.Beginning)
                    root.musicService.saveScrollPosition(root.currentGroupsScrollKey(), albumFolderGrid.contentY)
                }
                root._restoringScroll = false
                root.ensureVisibleGroupsLoaded()
                // Pre-warm previous page when landing near top of a page so scrolling up to previous letter is instant
                const p = Math.floor(targetIndex / root.groupsPageSize)
                if (p > 0 && (targetIndex % root.groupsPageSize) < 24) root.musicService.ensureGroupPage(p - 1)
            })
        }
    }

    function scrollToActiveTrack() {
        if (preview || !liveBound) return
        if (viewMode === "tracks" && !addingTracksMode && filteredTracks.length > 0 && currentIndex >= 0) {
            const visibleIdx = filteredTracks.findIndex(t => t && t.originalIndex === currentIndex)
            if (visibleIdx >= 0 && trackList)
                trackList.positionViewAtIndex(visibleIdx, ListView.Center)
        } else if (activeGroup && Array.isArray(activeGroup.tracks) && activeGroup.tracks.length > 0 && currentIndex >= 0) {
            const gIdx = activeGroup.tracks.findIndex(t => t && t.originalIndex === currentIndex)
            if (gIdx >= 0 && groupDetailView.trackList)
                groupDetailView.trackList.positionViewAtIndex(gIdx, ListView.Center)
        }
    }

    // --- Actions delegated to the profile-shared MusicService ---
    function refreshLibrary() { if (liveBound) musicService.rescanLibrary() }
    function cancelIndexScan() { if (liveBound) musicService.cancelBackgroundWork() }
    function enrichTrackAction(trackPath, useFingerprint) {
        if (!liveBound || !trackPath) return
        closeTrackMenu()
        musicService.enrichSingleTrack(trackPath, !!useFingerprint)
    }
    function closeAllOverlays(exceptName) {
        if (exceptName !== "context") closeTrackMenu()
        if (exceptName !== "queue") queuePanelOpen = false
        if (exceptName !== "target") targetPickerOpen = false
        if (exceptName !== "genre") genrePickerOpen = false
        if (exceptName !== "backdrop") backdropMenuOpen = false
        if (exceptName !== "cover") coverPickerOpen = false
        if (exceptName !== "drawer" && playlistDrawerItem) playlistDrawerItem.opened = false
    }
    function openNewPlaylistForm() {
        confirmDeleteId = ""
        renamingPlaylistId = ""
        closeAllOverlays("drawer")
        if (!playlistPane.showSidebar && playlistDrawerItem) playlistDrawerItem.opened = true
        creatingPlaylist = true
        if (playlistPane.showSidebar && playlistsSidebar) playlistsSidebar.focusNewPlaylistInput()
    }
    function openCoverPickerForTrack(trackPath) {
        if (!liveBound || !trackPath) return
        closeAllOverlays("cover")
        coverPickerOpen = true
        musicService.fetchCoverCandidates(trackPath, true)
    }
    function closeCoverPicker() {
        coverPickerOpen = false
    }
    function reloadCoverCandidates(includeOnline) {
        if (!liveBound || !musicService.coverPickerTrackPath) return
        musicService.fetchCoverCandidates(musicService.coverPickerTrackPath, includeOnline !== false)
    }
    function applyCoverCandidate(mode, value) {
        if (!liveBound || !musicService.coverPickerTrackPath) return
        musicService.applyAlbumCover(musicService.coverPickerTrackPath, mode, value, function(ok) {
            if (ok) coverPickerOpen = false
        })
    }
    function browseLocalCoverAction() {
        if (!liveBound || !musicService.coverPickerTrackPath) return
        musicService.pickLocalCoverFile(musicService.coverPickerFolderPath, musicService.coverPickerTrackPath, function(ok) {
            if (ok) coverPickerOpen = false
        })
    }
    function loadMoreTracks() { if (liveBound) musicService.loadMoreTracks() }
    function loadMoreGroups() { if (liveBound) musicService.loadMoreGroups() }
    onSearchQueryChanged: { if (liveBound) musicService.setSearchQuery(searchQuery) }
    function selectPlaylist(plId) {
        if (!liveBound || !plId) return
        confirmDeleteId = ""
        renamingPlaylistId = ""
        addingTracksMode = false
        musicService.selectPlaylist(plId)
        activePlaylistSelected(plId)
    }
    function openBuiltInTrackPickerFor(plId) {
        if (!liveBound) return
        if (plId && plId !== currentPlaylistId) selectPlaylist(plId)
        playlistDrawerItem.opened = false
        addingTracksMode = true
        creatingPlaylist = false
        confirmDeleteId = ""
        addSearchQuery = ""
        musicService.ensureLibraryTracksLoaded()
    }
    function createPlaylistAction(name) { if (liveBound) musicService.createPlaylist(name) }
    function commitTrackReorder(fromIdx, toIdx) { if (liveBound) musicService.commitTrackReorder(fromIdx, toIdx) }
    function addSingleTrackToPlaylist(playlistId, trackPath) { if (liveBound) musicService.addTracksToPlaylist(playlistId, [trackPath]) }
    function addTracksToPlaylist(playlistId, paths) {
        if (!liveBound) return
        targetPickerOpen = false
        pendingAddPaths = []
        pendingAddLabel = ""
        musicService.addTracksToPlaylist(playlistId, paths)
    }
    function requestAddTracks(paths, label) {
        if (!liveBound || !Array.isArray(paths)) return
        const clean = paths.filter(p => typeof p === "string" && p.length > 0)
        if (clean.length === 0) return
        const targets = managedPlaylists
        if (targets.length === 0) {
            openNewPlaylistForm()
            musicService.showFeedback(root.tr("music.createPlaylistHint", null, "Crée une playlist (.m3u8) pour y ajouter des pistes."))
            return
        }
        if (targets.length === 1) {
            addTracksToPlaylist(targets[0].id, clean)
            return
        }
        closeAllOverlays("target")
        pendingAddPaths = clean
        pendingAddLabel = label || root.trn("music.tracksCount", clean.length, { count: clean.length }, "{count} piste", "{count} pistes")
        targetPickerOpen = true
    }
    function removeTrackFromCurrent(origIdx) { if (liveBound) musicService.removeTrackFromCurrent(origIdx) }
    function toggleFavoriteTrack(trackPath) { if (liveBound) musicService.toggleFavoriteTrack(trackPath) }
    function commitRenamePlaylist(playlistId, newName) {
        renamingPlaylistId = ""
        if (liveBound) musicService.commitRenamePlaylist(playlistId, newName)
    }
    function duplicatePlaylistAction(playlistId) {
        confirmDeleteId = ""
        renamingPlaylistId = ""
        if (liveBound) musicService.duplicatePlaylist(playlistId)
    }
    function deleteManagedPlaylist(playlistId) {
        confirmDeleteId = ""
        renamingPlaylistId = ""
        addingTracksMode = false
        if (liveBound) musicService.deleteManagedPlaylist(playlistId)
    }
    function excludeFolderAction(dirPath) {
        closeTrackMenu()
        if (liveBound) musicService.excludeFolder(dirPath)
    }

    function cycleSortModeAction() { if (liveBound) musicService.cycleSortMode() }
    function resetSortModeAction() { if (liveBound) musicService.setSortMode("custom") }
    function setViewModeAction(mode) {
        closeAllOverlays()
        if (liveBound) {
            if (mode === viewMode && activeGroup) musicService.selectGroup("")
            else musicService.setViewMode(mode)
        }
    }
    function cycleViewModeAction() {
        closeAllOverlays()
        if (liveBound) musicService.cycleViewMode()
    }
    function selectGroupAction(groupKey, groupMeta) { if (liveBound) musicService.selectGroup(groupKey, groupMeta) }
    function openTrackMenu(track, origIdx) {
        if (!liveBound || !track || !track.path) return
        closeAllOverlays("context")
        contextTrack = track
        contextTrackIndex = (typeof origIdx === "number") ? origIdx : -1
    }
    function closeTrackMenu() {
        contextTrack = null
        contextTrackIndex = -1
    }
    function setBackdropSetting(key, value) {
        if (preview) return
        settingRequested(key, value)
    }
    function locateCurrentTrackInLibrary() {
        if (preview || !currentTrack || !currentTrack.path) return
        closeAllOverlays()
        libraryOpen = true
        jumpToCurrentTrackGroup("")
    }

    function jumpToTrackGroup(track, mode) {
        closeAllOverlays()
        searchQuery = ""
        addingTracksMode = false
        libraryOpen = true
        if (liveBound) musicService.jumpToTrackGroup(track, mode)
    }
    function jumpToCurrentTrackGroup(mode) {
        if (preview || !currentTrack || !currentTrack.path) return
        jumpToTrackGroup(currentTrack, mode || "")
    }

    function enqueueTrackNext(track) { if (liveBound) musicService.enqueueTrackNext(track) }
    function enqueueTrackLast(track) { if (liveBound) musicService.enqueueTrackLast(track) }
    function removeQueueAt(idx) { if (liveBound) musicService.removeQueueAt(idx) }
    function moveQueueAt(fromIdx, toIdx) { if (liveBound) musicService.moveQueueAt(fromIdx, toIdx) }
    function clearQueue() { if (liveBound) musicService.clearQueue() }
    function playQueuedTrack(track, startImmediately) { if (liveBound) musicService.playQueuedTrack(track, startImmediately) }
    function playQueueAtIndex(idx) { if (liveBound) musicService.playQueueAtIndex(idx) }
    function playGroupTracks(groupTracks, startIndex) {
        if (!liveBound) return
        musicService.playGroupTracks(groupTracks, startIndex)
        if (!addingTracksMode) libraryOpen = false
    }
    function playGroupCard(groupObj) {
        if (!liveBound || !groupObj) return
        if (Array.isArray(groupObj.tracks) && groupObj.tracks.length > 0) {
            if (groupObj.key) musicService.selectGroup(groupObj.key, groupObj)
            musicService.playGroupTracks(groupObj.tracks, 0)
        } else if (groupObj.key) {
            musicService.playGroupByKey(groupObj.key)
        }
        if (!addingTracksMode) libraryOpen = false
    }
    function enqueueGroupTracks(groupTracks) { if (liveBound) musicService.enqueueGroupTracks(groupTracks) }

    function playIndex(idx, startImmediately) {
        if (!liveBound) return
        musicService.playIndex(idx, startImmediately)
        if (startImmediately && !addingTracksMode) libraryOpen = false
    }
    function togglePlayPause() { if (liveBound) musicService.togglePlayPause() }
    function playNext(autoEnd) { if (liveBound) musicService.playNext(autoEnd) }
    function playPrevious() { if (liveBound) musicService.playPrevious() }
    function seekTo(ms) { if (liveBound) musicService.seek(ms) }
    function setVolume(lvl) { if (liveBound) musicService.setVolume(lvl) }
    function toggleMute() { if (liveBound) musicService.toggleMute() }
    function toggleShuffle() { if (liveBound) musicService.toggleShuffle() }
    function cycleRepeatMode() { if (liveBound) musicService.cycleRepeatMode() }

    function cycleWaveformStyleAction() {
        if (preview) return
        const next = MusicLogic.cycleWaveformStyle(activeWaveformStyle)
        activeWaveformStyle = next
        settingRequested("waveformStyle", next)
        if (nowPlayingView) nowPlayingView.requestWaveformPaint()
    }

    Component.onCompleted: {
        _syncLyricsPrefsToService()
        if (liveBound) {
            if (prefs.lyricsDefaultMode && prefs.lyricsDefaultMode !== "off" && musicService.lyricsMode === "off") {
                musicService.setLyricsMode(prefs.lyricsDefaultMode)
            }
            if (!musicService.libraryLoaded) musicService.refreshLibrary()
            else Qt.callLater(scrollToActiveTrack)
        }
    }

    // Reusable extracted UI primitives (shared with modules/music/*)
    component IconGlyph: MusicMod.MusicIconGlyph {}
    component PlayerBtn: MusicMod.MusicPlayerBtn {
        theme: root.theme
        preview: root.preview
    }
    component MediaCtrlBtn: MusicMod.MusicMediaCtrlBtn {
        theme: root.theme
        isPlaying: root.isPlaying
    }

    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: root.border.width
        radius: Math.max(0, root.radius - root.border.width)

        Item {
            id: splitHost
            anchors.fill: parent

            // Non-blocking pointer/touch wake handler for auto-hiding chrome
            HoverHandler {
                id: chromeWakeHover
                onPointChanged: root.wakeChrome()
            }
            TapHandler {
                gesturePolicy: TapHandler.ReleaseWithinBounds
                grabPermissions: PointerHandler.CanTakeOverFromAnything
                onTapped: root.wakeChrome()
            }

            // D3 top hairline progress bar (visible even when playlist column is hidden)
            Item {
                id: topIndexBar
                visible: !root.preview && root.indexing
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 2
                z: 20
                clip: true
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                }
                Rectangle {
                    id: topIndexFill
                    height: parent.height
                    width: root.indexPercent >= 0 ? Math.max(8, parent.width * (root.indexPercent / 100.0)) : Math.max(36, parent.width * 0.24)
                    x: root.indexPercent >= 0 ? 0 : indeterminateX
                    color: root.theme.accent
                    property real indeterminateX: 0
                    SequentialAnimation on indeterminateX {
                        running: topIndexBar.visible && root.indexPercent < 0
                        loops: Animation.Infinite
                        NumberAnimation { from: -topIndexFill.width; to: topIndexBar.width; duration: 1100; easing.type: Easing.InOutQuad }
                    }
                    Behavior on width { enabled: root.indexPercent >= 0; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }

            // FULL-BLEED MULTI-MODE BACKDROP (cover_blur | solid | gradient | image | plasma)
            MusicMod.MusicBackdrop {
                id: playerBackdrop
                anchors.fill: parent
                z: 0
                theme: root.theme
                coverUrl: root.currentCoverUrl
                mode: root.prefs.backdropMode
                fallbackMode: root.prefs.backdropFallback
                blurPercent: root.prefs.backdropBlur
                dimPercent: root.prefs.backdropDim
                color1: root.prefs.backdropColor1
                color2: root.prefs.backdropColor2
                imagePath: root.prefs.backdropImage
                plasmaPalette: root.prefs.backdropPlasmaPalette
                animStyle: root.prefs.backdropAnimStyle
                reactivityPercent: root.prefs.backdropReactivity
                speedPercent: root.prefs.backdropAnimSpeed
                liveLevel: root.liveLevel
                isPlaying: root.isPlaying
                active: root.activePage
                preview: root.preview
                libraryOpen: root.libraryOpen
            }

            readonly property int dockMargin: root.compactHeight ? 6 : 10
            readonly property int dockHeight: root.compactHeight ? 46 : 52
            readonly property int dockReserved: dockHeight + dockMargin * 2

            // PRIMARY VIEW: Clean Full-Frame Now Playing (Vertically centered Cover left + Full-height Waveform right)
            MusicMod.MusicNowPlayingView {
                id: nowPlayingView
                host: root
                anchors.fill: parent
                z: 2
                visible: opacity > 0.01
                opacity: root.libraryOpen ? 0.0 : 1.0
                scale: root.libraryOpen ? 0.97 : 1.0
                enabled: !root.libraryOpen
                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }

            // LIBRARY OVERLAY PANEL (full-height Spotify/Apple Music glass sidebar + airy content pane)
            Rectangle {
                id: playlistPane
                anchors.fill: parent
                z: 4
                visible: opacity > 0.01
                opacity: root.libraryOpen ? 1.0 : 0.0
                enabled: root.libraryOpen
                radius: 0
                color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.18)
                border.width: 0
                clip: true
                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                readonly property bool showSidebar: width >= 580
                readonly property bool inGroupDetail: !root.preview && !root.addingTracksMode && root.viewMode !== "tracks" && !!root.activeGroup

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    // LEFT: Translucent glass Playlists & Smart Views sidebar (wide screens)
                    MusicMod.MusicPlaylistsSidebar {
                        id: playlistsSidebar
                        host: root
                        visible: playlistPane.showSidebar
                        Layout.preferredWidth: Math.min(232, Math.max(188, Math.round(playlistPane.width * 0.25)))
                        Layout.fillHeight: true
                    }

                    // RIGHT: Airy glass library content column
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                    // Minimalist library header: swipe pill on narrow screens + airy playlist title & view tabs
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        // Subtle pull-down handle bar (visible on narrow screens without sidebar)
                        Item {
                            visible: !playlistPane.showSidebar
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            Rectangle {
                                anchors.centerIn: parent
                                width: 32; height: 3; radius: 2
                                color: playlistDrawerItem.opened ? root.theme.accent : root.theme.muted
                                opacity: playlistDrawerItem.opened ? 0.9 : (root.chromeIndicatorsVisible ? 0.42 : 0.0)
                                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.preview
                                cursorShape: Qt.PointingHandCursor
                                onClicked: playlistDrawerItem.opened = !playlistDrawerItem.opened
                            }
                        }

                        // Merged header when inside an Album / Artist / Folder group (regains ~75px on 1280x360)
                        RowLayout {
                            id: mergedGroupHeader
                            visible: playlistPane.inGroupDetail
                            Layout.fillWidth: true
                            spacing: 8

                            PlayerBtn {
                                id: groupBackBtn
                                btnSize: 34
                                activeState: true
                                tip: root.tr("music.backToGroupsTip", null, "Revenir à la liste")
                                onClicked: root.selectGroupAction("")
                                contentItem: Item {
                                    IconGlyph { anchors.centerIn: parent; width: 17; height: 17; name: "back"; ink: root.theme.accent }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 42
                                radius: 8
                                color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.6)
                                clip: true
                                Design.EdgeRoundedClip {
                                    anchors.fill: parent
                                    radius: 8
                                    Image {
                                        id: detailCoverImg
                                        anchors.fill: parent
                                        source: (!root.demoPreview && root.activeGroup && root.activeGroup.coverUrl) ? root.activeGroup.coverUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        smooth: true
                                        mipmap: true
                                        cache: true
                                        sourceSize: Qt.size(192, 192)
                                        visible: status === Image.Ready
                                    }
                                }
                                IconGlyph {
                                    visible: detailCoverImg.status !== Image.Ready
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    name: root.viewMode === "folders" ? "folder" : (root.viewMode === "artists" ? "artist" : "grid")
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
                                    font.pixelSize: root.zFont(14)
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
                                    font.pixelSize: root.zFont(11)
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }

                            PlayerBtn {
                                id: detailPlayPauseBtn
                                readonly property bool isDetailCurrent: root.isGroupCurrent(root.activeGroup)
                                readonly property bool isDetailPlaying: isDetailCurrent && root.isPlaying
                                btnSize: 36
                                primary: true
                                glyph: isDetailPlaying ? "pause" : "play"; glyphSize: 18
                                tip: isDetailPlaying
                                    ? root.tr("music.pauseGroupTip", null, "Mettre en pause")
                                    : root.tr("music.playGroupTip", null, "Lire tout l'album / dossier")
                                onClicked: {
                                    if (isDetailCurrent) root.togglePlayPause()
                                    else if (root.activeGroup) root.playGroupTracks(root.activeGroup.tracks)
                                }
                            }
                            PlayerBtn {
                                btnSize: 34
                                glyph: "queue"; glyphSize: 17; glyphColor: root.theme.accent
                                tip: root.tr("music.enqueueGroupTip", null, "Ajouter tout à la file « À suivre »")
                                onClicked: if (root.activeGroup) root.enqueueGroupTracks(root.activeGroup.tracks)
                            }
                            PlayerBtn {
                                btnSize: 34
                                glyph: "addTracks"; glyphSize: 17; glyphColor: root.theme.text
                                tip: root.tr("music.addGroupToPlaylistTip", null, "Ajouter tout à une playlist")
                                onClicked: if (root.activeGroup) root.requestAddTracks(root.activeGroup.tracks.map(t => t.path), root.activeGroup.title)
                            }
                            PlayerBtn {
                                visible: !root.preview && !!(root.activeGroup && root.activeGroup.tracks && root.activeGroup.tracks.length > 0 && root.activeGroup.tracks[0].path)
                                btnSize: 34
                                glyph: "backdrop"; glyphSize: 17; glyphColor: root.theme.text
                                tip: root.tr("music.changeCoverTip", null, "Changer la jaquette (image locale ou en ligne)")
                                onClicked: {
                                    if (root.activeGroup && root.activeGroup.tracks && root.activeGroup.tracks.length > 0)
                                        root.openCoverPickerForTrack(root.activeGroup.tracks[0].path)
                                }
                            }
                            PlayerBtn {
                                id: hideGroupFolderBtn
                                visible: !root.preview && !!(root.activeGroup && root.activeGroup.folderPath)
                                btnSize: 34
                                glyph: "eyeOff"; glyphSize: 17
                                tip: root.tr("music.hideFolderLibraryTip", null, "Masquer ce dossier de la bibliothèque (sans supprimer les fichiers)")
                                onClicked: if (root.activeGroup && root.activeGroup.folderPath) root.excludeFolderAction(root.activeGroup.folderPath)
                            }

                            // Explicit "Lecture" / "Now Playing" pill button (also available inside group detail)
                            Rectangle {
                                Layout.preferredHeight: 34
                                implicitWidth: Math.max(36, grpBackNowRow.implicitWidth + 16)
                                radius: 17
                                color: grpBackNowArea.containsMouse
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.28)
                                    : Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, grpBackNowArea.containsMouse ? 0.85 : 0.55)
                                RowLayout {
                                    id: grpBackNowRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    IconGlyph {
                                        Layout.preferredWidth: 14; Layout.preferredHeight: 14
                                        name: "play"
                                        ink: root.theme.accent
                                    }
                                    Text {
                                        visible: playlistPane.width >= 600
                                        text: root.tr("music.nowPlayingBtn", null, "Lecture")
                                        color: root.theme.accent
                                        font.pixelSize: 12
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                }
                                MouseArea {
                                    id: grpBackNowArea
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.libraryOpen = false
                                }
                            }
                        }

                        // Standard Library header (hidden when mergedGroupHeader is active)
                        RowLayout {
                            visible: !playlistPane.inGroupDetail
                            Layout.fillWidth: true
                            spacing: 8

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: stdHeaderCol.implicitHeight
                                ColumnLayout {
                                    id: stdHeaderCol
                                    anchors.fill: parent
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.preview ? "Bibliothèque" : (root.currentPlaylistName || "Playlist")
                                        color: root.theme.text
                                        opacity: 0.92
                                        font.pixelSize: 16
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.preview
                                            ? "4 pistes"
                                            : MusicLogic.formatPlaylistMeta(root.totalTracksCount > 0 ? root.totalTracksCount : root.tracks.length, root.currentPlaylistDuration, "")
                                        color: root.theme.muted
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                                MouseArea {
                                    visible: !playlistPane.showSidebar
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: playlistDrawerItem.opened = !playlistDrawerItem.opened
                                }
                            }

                            // D3 compact indexing badge ("24 %") + Stop button right next to playlist title
                            Rectangle {
                                id: indexBadgePill
                                visible: !root.preview && root.indexing
                                Layout.preferredHeight: 28
                                implicitWidth: indexBadgeRow.implicitWidth + 12
                                radius: 14
                                color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                RowLayout {
                                    id: indexBadgeRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Rectangle {
                                        width: 7; height: 7; radius: 4
                                        color: root.theme.accent
                                        SequentialAnimation on opacity {
                                            running: indexBadgePill.visible
                                            loops: Animation.Infinite
                                            NumberAnimation { from: 1.0; to: 0.25; duration: 600 }
                                            NumberAnimation { from: 0.25; to: 1.0; duration: 600 }
                                        }
                                    }
                                    Text {
                                        text: root.indexShortBadge
                                        color: root.theme.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        id: deckStopIndexBtn
                                        width: 22; height: 22; radius: 11
                                        color: stopIdxDeckArea.containsMouse ? Qt.rgba(0.94, 0.47, 0.47, 0.25) : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 12; height: 12
                                            name: "close"
                                            ink: stopIdxDeckArea.containsMouse ? "#ef7777" : root.theme.muted
                                        }
                                        MouseArea {
                                            id: stopIdxDeckArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.cancelIndexScan()
                                        }
                                    }
                                }
                            }

                            // Segmented glass view-mode switcher (Pistes | Albums | Artistes | Dossiers) on wide screens
                            Rectangle {
                                id: viewModeSegmentedBar
                                visible: !root.addingTracksMode && playlistPane.width >= 680
                                    && (root.preview || root.totalTracksCount > 0 || root.tracks.length > 0 || root.searchQuery.length > 0)
                                Layout.preferredHeight: 34
                                implicitWidth: segRow.implicitWidth + 6
                                radius: 17
                                color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.48)
                                border.width: 1
                                border.color: Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.10)
                                RowLayout {
                                    id: segRow
                                    anchors.centerIn: parent
                                    spacing: 2
                                    Repeater {
                                        model: MusicLogic.VIEW_MODES
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool isSel: root.viewMode === modelData.id
                                            height: 28
                                            width: segLbl.implicitWidth + 18
                                            radius: 14
                                            color: isSel
                                                ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.24)
                                                : (segArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.08) : "transparent")
                                            Text {
                                                id: segLbl
                                                anchors.centerIn: parent
                                                text: {
                                                    void root.activeLocale
                                                    return MusicLogic.viewModeShortLabel(modelData.id, root.i18n)
                                                }
                                                color: isSel ? root.theme.accent : root.theme.muted
                                                font.pixelSize: 12
                                                font.bold: isSel
                                                textFormat: Text.PlainText
                                            }
                                            MouseArea {
                                                id: segArea
                                                anchors.fill: parent
                                                enabled: !root.preview
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.setViewModeAction(modelData.id)
                                            }
                                        }
                                    }
                                }
                            }

                            // Compact view-mode switcher pill on narrow screens (< 680 px)
                            Rectangle {
                                id: viewModePill
                                visible: !root.addingTracksMode && !viewModeSegmentedBar.visible
                                    && (root.preview || root.totalTracksCount > 0 || root.tracks.length > 0 || root.searchQuery.length > 0)
                                Layout.preferredHeight: 34
                                implicitWidth: viewPillRow.implicitWidth + 18
                                radius: 17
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
                                    spacing: 5
                                    IconGlyph {
                                        width: 16; height: 16
                                        name: root.viewMode === "albums" ? "grid"
                                            : (root.viewMode === "artists" ? "artist"
                                                : (root.viewMode === "folders" ? "folder" : "playlist"))
                                        ink: root.viewMode !== "tracks" ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        text: {
                                            void root.activeLocale
                                            return MusicLogic.viewModeShortLabel(root.viewMode, root.i18n)
                                        }
                                        color: root.viewMode !== "tracks" ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 12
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
                                Layout.preferredHeight: 34
                                implicitWidth: Math.max(34, queueBtnRow.implicitWidth + 16)
                                radius: 17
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
                                    spacing: 4
                                    IconGlyph {
                                        width: 16; height: 16
                                        name: "queue"
                                        ink: (root.queuePanelOpen || root.playQueue.length > 0) ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        visible: root.playQueue.length > 0
                                        text: String(root.playQueue.length)
                                        color: root.theme.accent
                                        font.pixelSize: 12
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
                                        const next = !root.queuePanelOpen
                                        root.closeAllOverlays("queue")
                                        root.queuePanelOpen = next
                                    }
                                }
                            }

                            // Narrow-screen playlist drawer trigger (hidden when wide sidebar is shown)
                            PlayerBtn {
                                id: drawerToggleBtn
                                visible: !playlistPane.showSidebar
                                btnSize: 34
                                enabled: !root.preview
                                activeState: playlistDrawerItem.opened
                                tip: root.tr("music.openDrawerTip", null, "Ouvrir le tiroir des playlists (glisser vers le bas)")
                                onClicked: {
                                    const next = !playlistDrawerItem.opened
                                    if (next) root.closeAllOverlays("drawer")
                                    playlistDrawerItem.opened = next
                                }
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent; width: 18; height: 18
                                        name: playlistDrawerItem.opened ? "up" : "down"
                                        ink: playlistDrawerItem.opened ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }

                            // Explicit "Lecture" / "Now Playing" pill button to return to Now Playing view
                            Rectangle {
                                id: backToNowPlayingBtn
                                visible: root.libraryOpen
                                Layout.preferredHeight: 34
                                implicitWidth: Math.max(36, backNowRow.implicitWidth + 16)
                                radius: 17
                                color: backNowArea.containsMouse
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.28)
                                    : Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, backNowArea.containsMouse ? 0.85 : 0.55)
                                RowLayout {
                                    id: backNowRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    IconGlyph {
                                        Layout.preferredWidth: 14; Layout.preferredHeight: 14
                                        name: "play"
                                        ink: root.theme.accent
                                    }
                                    Text {
                                        visible: playlistPane.width >= 480
                                        text: root.tr("music.nowPlayingBtn", null, "Lecture")
                                        color: root.theme.accent
                                        font.pixelSize: 12
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                }
                                MouseArea {
                                    id: backNowArea
                                    anchors.fill: parent
                                    enabled: !root.preview
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.libraryOpen = false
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
                                text: root.tr("music.addFromFolder", { count: root.filteredLibraryTracks.length }, "Ajouter depuis le dossier (" + root.filteredLibraryTracks.length + ")")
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
                                caption: root.tr("music.addAllShownCaption", { count: root.filteredLibraryTracks.length }, "+ Tout (" + root.filteredLibraryTracks.length + ")")
                                tip: root.tr("music.addAllShownTip", null, "Ajouter toutes les pistes affichées (anti-doublon)")
                                onClicked: root.addTracksToPlaylist(root.currentPlaylistId, root.filteredLibraryTracks.map(t => t.path))
                            }
                            PlayerBtn {
                                btnSize: 25
                                primary: true
                                caption: root.tr("music.done", null, "Terminé")
                                onClicked: root.addingTracksMode = false
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 8
                            color: root.theme.panel
                            border.width: 1
                            border.color: addSearchInput.activeFocus ? root.theme.accent : root.theme.border
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10; anchors.rightMargin: 3
                                spacing: 4
                                TextInput {
                                    id: addSearchInput
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.theme.text
                                    font.pixelSize: 13
                                    clip: true
                                    maximumLength: 80
                                    text: root.addSearchQuery
                                    onTextChanged: root.addSearchQuery = text
                                    Keys.onEscapePressed: { text = ""; focus = false }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: root.tr("music.searchToAddPlaceholder", null, "Chercher un titre à ajouter…")
                                        color: root.theme.muted
                                        font.pixelSize: 12
                                        visible: !addSearchInput.text
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                                Rectangle {
                                    visible: root.addSearchQuery.length > 0
                                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 15
                                    color: addClearArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.14) : "transparent"
                                    IconGlyph { anchors.centerIn: parent; width: 14; height: 14; name: "close"; ink: root.theme.muted }
                                    MouseArea {
                                        id: addClearArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { addSearchInput.text = ""; root.addSearchQuery = "" }
                                    }
                                }
                            }
                        }
                    }

                    // Quick search bar + HD/Genre filters + batch "+ Tout" button (hidden inside group detail to maximize track list height)
                    RowLayout {
                        id: trackFilterBar
                        visible: !root.preview && !root.addingTracksMode && !playlistPane.inGroupDetail && (!root.compactHeight || root.searchQuery.length > 0)
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 8
                            color: root.theme.panel
                            border.width: 1
                            border.color: trackFilterInput.activeFocus ? root.theme.accent : root.theme.border
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10; anchors.rightMargin: 3
                                spacing: 4
                                TextInput {
                                    id: trackFilterInput
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.theme.text
                                    font.pixelSize: 13
                                    clip: true
                                    maximumLength: 80
                                    onTextChanged: if (root.searchQuery !== text) root.searchQuery = text
                                    Keys.onEscapePressed: { text = ""; root.searchQuery = ""; focus = false }
                                    Connections {
                                        target: root
                                        function onSearchQueryChanged() {
                                            if (trackFilterInput.text !== root.searchQuery)
                                                trackFilterInput.text = root.searchQuery
                                        }
                                    }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: root.viewMode === "folders"
                                            ? root.tr("music.searchFoldersPlaceholder", null, "Rechercher un dossier, artiste, style…")
                                            : (root.viewMode === "artists"
                                                ? root.tr("music.searchArtistsPlaceholder", null, "Rechercher un artiste, style…")
                                                : (root.viewMode === "albums"
                                                    ? root.tr("music.searchAlbumsPlaceholder", null, "Rechercher un album, artiste, style…")
                                                    : root.tr("music.searchTracksPlaceholder", null, "Filtrer les pistes (titre, artiste, FLAC…)")))
                                        color: root.theme.muted
                                        font.pixelSize: 12
                                        visible: !trackFilterInput.text
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                                Rectangle {
                                    id: searchClearBtn
                                    visible: root.searchQuery.length > 0
                                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 15
                                    color: searchClearArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.14) : "transparent"
                                    IconGlyph { anchors.centerIn: parent; width: 14; height: 14; name: "close"; ink: root.theme.muted }
                                    MouseArea {
                                        id: searchClearArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { trackFilterInput.text = ""; root.searchQuery = "" }
                                    }
                                }
                            }
                        }
                        // Reversible quick sort pill (Tracks view — placed in filter bar so top tabs never shift)
                        Rectangle {
                            id: sortModePill
                            visible: root.viewMode === "tracks" && (root.totalTracksCount > 1 || root.tracks.length > 1 || root.searchQuery.length > 0)
                            Layout.preferredHeight: 34
                            implicitWidth: sortPillRow.implicitWidth + 16
                            radius: 8
                            color: root.sortMode !== "custom"
                                ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                : (sortPillArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.55))
                            border.width: 1
                            border.color: root.sortMode !== "custom"
                                ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                : root.theme.border
                            RowLayout {
                                id: sortPillRow
                                anchors.centerIn: parent
                                spacing: 5
                                IconGlyph {
                                    width: 15; height: 15
                                    name: "sort"
                                    ink: root.sortMode !== "custom" ? root.theme.accent : root.theme.muted
                                }
                                Text {
                                    text: {
                                        void root.activeLocale
                                        return MusicLogic.sortModeShortLabel(root.sortMode, root.i18n)
                                    }
                                    color: root.sortMode !== "custom" ? root.theme.accent : root.theme.muted
                                    font.pixelSize: 12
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

                        // Grid <-> List layout toggle (Albums / Artists / Folders — placed in filter bar so top tabs never shift)
                        Rectangle {
                            id: groupsLayoutToggleBtn
                            visible: root.viewMode !== "tracks" && !root.activeGroup && (root.totalGroupsCount > 0 || root.groupedCollections.length > 0)
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: 8
                            color: root.groupsLayout === "list"
                                ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                : (layoutToggleArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.55))
                            border.width: 1
                            border.color: root.groupsLayout === "list"
                                ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                : root.theme.border
                            IconGlyph {
                                anchors.centerIn: parent
                                width: 16; height: 16
                                name: root.groupsLayout === "list" ? "grid" : "playlist"
                                ink: (root.groupsLayout === "list" || layoutToggleArea.containsMouse) ? root.theme.accent : root.theme.muted
                            }
                            MouseArea {
                                id: layoutToggleArea
                                anchors.fill: parent
                                enabled: !root.preview
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleGroupsLayoutAction()
                            }
                        }

                        PlayerBtn {
                            id: hdFilterPill
                            visible: root.currentPlaylistId !== "smart:lossless"
                            btnSize: 34
                            activeState: root.hdOnlyFilter
                            caption: "HD"
                            captionSize: 11
                            tip: root.tr("music.hdFilterTip", null, "Filtrer uniquement les pistes Lossless / Hi-Res")
                            onClicked: root.toggleHdFilterAction()
                        }
                        PlayerBtn {
                            id: genreFilterPill
                            visible: root.availableGenres.length > 0 || root.genreFilter.length > 0
                            btnSize: 34
                            activeState: root.genreFilter.length > 0 || root.genrePickerOpen
                            caption: root.genreFilter.length > 0 ? root.genreFilter : root.tr("music.genreFilterAll", null, "Genre")
                            captionSize: 11
                            tip: root.tr("music.genreFilterTip", null, "Filtrer par genre musical")
                            onClicked: {
                                const next = !root.genrePickerOpen
                                root.closeAllOverlays("genre")
                                root.genrePickerOpen = next
                                if (root.genrePickerOpen && root.liveBound) root.musicService.refreshGenres()
                            }
                        }
                        PlayerBtn {
                            id: batchAddFilteredBtn
                            visible: root.searchQuery.length > 0 && root.filteredTracks.length > 0
                            btnSize: 34
                            activeState: true
                            caption: root.tr("music.addAllShownCaption", { count: root.filteredTracks.length }, "+ Tout (" + root.filteredTracks.length + ")")
                            captionSize: 11
                            tip: root.tr("music.addAllFilteredTip", null, "Ajouter toutes les pistes filtrées dans une playlist")
                            onClicked: root.requestAddTracks(
                                root.filteredTracks.map(t => t.path),
                                root.trn("music.filteredTracksLabel", root.filteredTracks.length, { count: root.filteredTracks.length }, "{count} piste filtrée", "{count} pistes filtrées")
                            )
                        }
                    }

                    // Tracks list with subtle auto-hiding scrollbar, reserved gutter and drag-and-drop reorder (+10%)
                    Item {
                        id: trackListContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // Virtualized track list + drag-and-drop reorder (extracted component)
                        MusicMod.MusicTrackListView {
                            id: trackList
                            host: root
                            anchors.fill: parent
                        }

                        // Albums / Folders cover-art GridView (extracted component)
                        MusicMod.MusicGroupsGridView {
                            id: albumFolderGrid
                            host: root
                            anchors.fill: parent
                            anchors.rightMargin: root.showAzRail ? 20 : 0
                        }

                        // Albums / Folders horizontal ListView (extracted component)
                        MusicMod.MusicGroupsListView {
                            id: albumFolderListView
                            host: root
                            anchors.fill: parent
                            anchors.rightMargin: root.showAzRail ? 20 : 0
                        }

                        // Album / Folder detail view (extracted component)
                        MusicMod.MusicGroupDetailView {
                            id: groupDetailView
                            host: root
                            anchors.fill: parent
                        }

                        // Empty-results message when search/filters return 0 items (keeps filter bar visible + 1-tap clear)
                        ColumnLayout {
                            id: searchEmptyState
                            visible: !root.preview && !root.addingTracksMode && !root.viewReloadFrozen
                                && (root.searchQuery.length > 0 || root.hdOnlyFilter || root.genreFilter.length > 0)
                                && ((root.viewMode === "tracks" && root.tracksListCount === 0)
                                    || (root.viewMode !== "tracks" && !root.activeGroup && root.groupsGridCount === 0))
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 24, 260)
                            spacing: 6
                            z: 5
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.searchQuery.length > 0
                                    ? root.tr("music.noSearchResults", { query: root.searchQuery }, "Aucun résultat pour « " + root.searchQuery + " »")
                                    : root.tr("music.noFilterResults", null, "Aucune piste ne correspond aux filtres actifs")
                                color: root.theme.muted
                                font.pixelSize: 12
                                font.bold: true
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                            PlayerBtn {
                                Layout.alignment: Qt.AlignHCenter
                                btnSize: 26
                                activeState: true
                                caption: root.tr("music.clearSearch", null, "Effacer la recherche")
                                onClicked: {
                                    trackFilterInput.text = ""
                                    root.searchQuery = ""
                                    if (root.hdOnlyFilter) root.toggleHdFilterAction()
                                    if (root.genreFilter.length > 0) root.setGenreFilterAction("")
                                }
                            }
                        }

                        // P3: Quick A-Z alphabetical jump rail + loupe bubble (extracted component)
                        MusicMod.MusicAzRail {
                            host: root
                        }

                        // L3 (L1 part): Non-blocking floating pagination pill while loading next chunk
                        Rectangle {
                            id: loadingMorePill
                            visible: !root.preview && !root.viewReloadFrozen && ((root.viewMode === "tracks" && root.loadingMoreTracks) || (root.viewMode !== "tracks" && !root.activeGroup && root.loadingMoreGroups))
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            height: 24
                            width: loadingMoreRow.implicitWidth + 18
                            radius: 12
                            z: 7
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.92)
                            border.width: 1
                            border.color: root.theme.accent
                            RowLayout {
                                id: loadingMoreRow
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle {
                                    width: 6; height: 6; radius: 3
                                    color: root.theme.accent
                                    SequentialAnimation on opacity {
                                        running: loadingMorePill.visible
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 1.0; to: 0.25; duration: 500 }
                                        NumberAnimation { from: 0.25; to: 1.0; duration: 500 }
                                    }
                                }
                                Text {
                                    text: root.viewMode === "tracks"
                                        ? root.tr("music.loadingProgress", { loaded: root.loadedTracksCount, total: root.totalTracksCount }, "Chargement… " + root.loadedTracksCount + " / " + root.totalTracksCount)
                                        : root.tr("music.loadingProgress", { loaded: root.loadedGroupsCount, total: root.totalGroupsCount }, "Chargement… " + root.loadedGroupsCount + " / " + root.totalGroupsCount)
                                    color: root.theme.text
                                    font.pixelSize: 10
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        // L3 (L2 part): Desaturated & frozen overlay veil during full view reload (filter, sort, playlist, A-Z jump)
                        Rectangle {
                            id: viewLoadingVeil
                            visible: root.viewReloadFrozen
                            anchors.fill: parent
                            z: 8
                            radius: 6
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.42)
                            MouseArea { anchors.fill: parent; preventStealing: true }
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 24, veilCol.implicitWidth + 28)
                                height: veilCol.implicitHeight + 18
                                radius: 8
                                color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.95)
                                border.width: 1
                                border.color: root.theme.accent
                                ColumnLayout {
                                    id: veilCol
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.activeGroup
                                            ? root.tr("music.loadingTracks", null, "Chargement des pistes…")
                                            : (root.viewMode === "folders"
                                                ? root.tr("music.loadingFolders", null, "Chargement des dossiers…")
                                                : (root.viewMode === "artists"
                                                    ? root.tr("music.loadingArtists", null, "Chargement des artistes…")
                                                    : (root.viewMode === "albums"
                                                        ? root.tr("music.loadingAlbums", null, "Chargement des albums…")
                                                        : root.tr("music.loadingTracks", null, "Chargement des pistes…"))))
                                        color: root.theme.text
                                        font.pixelSize: 11
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                    Item {
                                        Layout.alignment: Qt.AlignHCenter
                                        width: 110; height: 3; clip: true
                                        Rectangle { anchors.fill: parent; radius: 2; color: root.theme.border }
                                        Rectangle {
                                            width: 38; height: parent.height; radius: 2
                                            color: root.theme.accent
                                            property real slideX: 0
                                            x: slideX
                                            SequentialAnimation on slideX {
                                                running: viewLoadingVeil.visible
                                                loops: Animation.Infinite
                                                NumberAnimation { from: -38; to: 110; duration: 900; easing.type: Easing.InOutQuad }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Per-track contextual action sheet ("⋯" / right-click / long-press — Wave 4 item 9)
                        // Lazy-loaded overlays (instantiated only while active)
                        Loader {
                            anchors.fill: parent
                            z: 10
                            active: !root.preview && !!root.contextTrack
                            sourceComponent: MusicMod.MusicTrackContextMenu {
                                host: root
                            }
                        }

                        Loader {
                            anchors.fill: parent
                            z: 9
                            active: !root.preview && root.targetPickerOpen
                            sourceComponent: MusicMod.MusicTargetPlaylistPicker {
                                host: root
                                onCreateNewRequested: {
                                    root.targetPickerOpen = false
                                    root.openNewPlaylistForm()
                                }
                            }
                        }

                        Loader {
                            anchors.fill: parent
                            z: 9
                            active: !root.preview && root.genrePickerOpen
                            sourceComponent: MusicMod.MusicGenrePicker {
                                host: root
                            }
                        }

                        Text {
                            visible: !root.preview && !root.viewReloadFrozen && !searchEmptyState.visible && !root.targetPickerOpen && !root.queuePanelOpen && !root.genrePickerOpen && !root.contextTrack && (
                                root.addingTracksMode
                                    ? root.filteredLibraryTracks.length === 0
                                    : (root.viewMode === "tracks" ? root.filteredTracks.length === 0 : (!root.activeGroup && root.groupedCollections.length === 0))
                            )
                            anchors.centerIn: parent
                            width: parent.width - 16
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            color: root.theme.muted
                            font.pixelSize: 12
                            text: root.addingTracksMode
                                ? root.tr("music.emptyFolderAddMode", null, "Aucune piste disponible dans le dossier musical.\nClique sur « Fichiers… » ou configure un dossier dans Studio.")
                                : root.currentPlaylistEditable
                                    ? (playlistPane.showSidebar
                                        ? root.tr("music.emptyPlaylistSidebarHint", null, "Playlist vide. Clique sur + à côté de cette playlist dans la colonne de gauche pour ajouter des musiques.")
                                        : root.tr("music.emptyPlaylistHint", null, "Playlist vide. Glisse vers le bas en haut de cette colonne pour ouvrir le tiroir des playlists et ajouter des musiques."))
                                    : root.tr("music.emptyFolderNoAudio", null, "Aucun fichier audio trouvé dans ce dossier.\nConfigure le chemin dans Studio (MP3, FLAC, WAV, OPUS, OGG, ALAC…).")
                            textFormat: Text.PlainText
                        }
                    }

                    // Lot C — Persistent compact mini-player docked at the bottom of the Library view
                    Rectangle {
                        id: libraryMiniPlayer
                        Layout.fillWidth: true
                        Layout.preferredHeight: 54
                        visible: root.libraryOpen && !root.preview && !!root.currentTrack
                        radius: 10
                        color: root.theme.surface
                        border.width: 1
                        border.color: root.theme.border
                        clip: true

                        // Thin top progress bar
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            height: 2
                            width: Math.max(0, Math.min(parent.width, Math.round(parent.width * root.progressRatio)))
                            color: root.theme.accent
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            anchors.topMargin: 4
                            anchors.bottomMargin: 4
                            spacing: 10

                            // Clickable cover + title/artist area returns to full Player view
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 10
                                    Rectangle {
                                        Layout.preferredWidth: 38
                                        Layout.preferredHeight: 38
                                        radius: 6
                                        color: root.theme.panel
                                        border.width: 1
                                        border.color: root.theme.border
                                        clip: true
                                        Image {
                                            anchors.fill: parent
                                            source: root.currentCoverUrl
                                            sourceSize: Qt.size(96, 96)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            visible: status === Image.Ready
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: !root.currentCoverUrl
                                            text: "♪"
                                            color: root.theme.accent
                                            font.pixelSize: 16
                                            font.bold: true
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.currentTitle
                                            color: root.theme.text
                                            font.pixelSize: 13
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.currentSubtitle
                                            color: root.theme.secondary
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.libraryOpen = false
                                }
                                Accessible.role: Accessible.Button
                                Accessible.name: root.tr("music.miniPlayer.backToPlayer", null, "Revenir au lecteur")
                            }

                            Rectangle {
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                radius: 18
                                color: root.theme.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: root.isPlaying ? "❚❚" : "▶"
                                    color: root.theme.bg
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.togglePlayPause()
                                }
                                Accessible.role: Accessible.Button
                                Accessible.name: root.tr("music.miniPlayer.playPause", null, "Lecture / Pause")
                            }

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 17
                                color: root.theme.panel
                                border.width: 1
                                border.color: root.theme.border
                                Text {
                                    anchors.centerIn: parent
                                    text: "⏭"
                                    color: root.theme.text
                                    font.pixelSize: 13
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.playNext(false)
                                }
                                Accessible.role: Accessible.Button
                                Accessible.name: root.tr("music.miniPlayer.next", null, "Piste suivante")
                            }
                        }
                    }
                    }
                }
            }

            // TOP-DOWN PLAYLIST MANAGEMENT DRAWER (narrow screens < 580px only; disabled when sidebar is visible)
            MusicMod.MusicPlaylistDrawer {
                id: playlistDrawerItem
                anchors.fill: playlistPane
                z: 6
                host: root
                paneVisible: playlistPane.visible && !playlistPane.showSidebar
                onOpenedChanged: if (opened) root.closeAllOverlays("drawer")
            }

            // GLOBAL PLAY QUEUE OVERLAY (accessible from both Now Playing and Library views)
            Loader {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 10
                anchors.bottomMargin: root.libraryOpen ? 10 : splitHost.dockReserved
                z: 15
                active: !root.preview && root.queuePanelOpen
                sourceComponent: MusicMod.MusicQueuePanel {
                    host: root
                }
            }

            // QUICK BACKDROP SWITCHER POPOVER (lazy-loaded)
            Loader {
                anchors.fill: parent
                z: 18
                active: !root.preview && root.backdropMenuOpen
                sourceComponent: MusicMod.MusicBackdropQuickMenu {
                    host: root
                }
            }

            // ALBUM COVER PICKER OVERLAY (local folder images + online candidates + file picker + reset)
            Loader {
                anchors.fill: parent
                z: 22
                active: !root.preview && root.coverPickerOpen
                sourceComponent: MusicMod.MusicCoverPicker {
                    host: root
                }
            }

            // FLOATING GLASSMORPHIC TRANSPORT DOCK BAR (draggable via grip handle with persisted position, auto-fades when idle)
            MusicMod.MusicTransportBar {
                id: transportBar
                host: root
                readonly property real savedDockX: liveServiceBound && musicService.dockPosX >= 0 ? musicService.dockPosX : root.prefs.dockPosX
                readonly property real savedDockY: liveServiceBound && musicService.dockPosY >= 0 ? musicService.dockPosY : root.prefs.dockPosY
                readonly property real effDockX: root.dockDragging ? root._liveDockX : savedDockX
                readonly property real effDockY: root.dockDragging ? root._liveDockY : savedDockY
                dockMoved: effDockX >= 0 || effDockY >= 0
                readonly property real maxX: Math.max(0, splitHost.width - width - splitHost.dockMargin * 2)
                readonly property real maxY: Math.max(0, splitHost.height - height - splitHost.dockMargin * 2)
                width: Math.min(parent.width - splitHost.dockMargin * 2, transportBar.implicitWidth)
                height: splitHost.dockHeight
                x: effDockX >= 0
                    ? Math.round(splitHost.dockMargin + effDockX * maxX)
                    : Math.round((splitHost.width - width) / 2)
                y: effDockY >= 0
                    ? Math.round(splitHost.dockMargin + effDockY * maxY)
                    : Math.round(splitHost.height - height - splitHost.dockMargin)
                z: 12
                opacity: root.libraryOpen ? 0.0 : (root.dockDragging ? 0.42 : (root.chromeActive ? 1.0 : 0.0))
                visible: opacity > 0.01
                enabled: !root.libraryOpen && root.chromeActive
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.dockDragging ? 120 : (root.chromeActive && !root.libraryOpen ? 180 : 320)
                        easing.type: Easing.InOutCubic
                    }
                }
            }
        }
    }
}

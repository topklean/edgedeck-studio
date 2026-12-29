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
    property bool playlistOpen: true
    property bool userToggledPlaylist: false
    readonly property bool showSidePlaylist: wideLayout && (userToggledPlaylist ? playlistOpen : prefs.showPlaylist)
    readonly property bool showOverlayPlaylist: !wideLayout && playlistOpen && userToggledPlaylist
    property string activeWaveformStyle: prefs.waveformStyle
    property string groupsLayout: prefs.groupsLayout
    property int contentZoom: prefs.contentZoom
    readonly property real zf: contentZoom / 100.0
    function zFont(base) { return Math.max(8, Math.round(base * zf)) }
    function zPx(base) { return Math.max(12, Math.round(base * zf)) }
    readonly property int trackRowHeight: zPx(44)
    readonly property int trackRowPitch: trackRowHeight + 3
    readonly property int groupListRowHeight: zPx(56)
    readonly property int groupListPitch: groupListRowHeight + 4

    property string searchQuery: ""
    property bool scrubbing: false
    property real scrubRatio: 0
    property bool queuePanelOpen: false
    property bool genrePickerOpen: false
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
    readonly property bool currentTrackIsFavorite: !preview && liveBound && musicService.currentTrackIsFavorite
    readonly property var upNextInfo: {
        if (demoPreview) return MusicLogic.peekNextTrack(MusicLogic.demoTracks(), 0, "all", false, [], [])
        return liveServiceBound ? musicService.upNextInfo : null
    }
    readonly property string upNextText: {
        void activeLocale
        return MusicLogic.formatUpNext(upNextInfo, i18n)
    }

    readonly property bool canReorderTracks: !preview && !addingTracksMode && viewMode === "tracks" && !currentPlaylistIsSmart && searchQuery.length === 0 && sortMode === "custom" && tracks.length > 1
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
    property bool _lastPrefShowPlaylist: true
    onPrefsChanged: {
        if (!_prefsInitialized || Math.abs(prefs.splitRatio - _lastPrefSplitRatio) > 0.0005) {
            splitRatio = prefs.splitRatio
            _lastPrefSplitRatio = prefs.splitRatio
        }
        if (!_prefsInitialized || prefs.showPlaylist !== _lastPrefShowPlaylist) {
            playlistOpen = prefs.showPlaylist
            userToggledPlaylist = false
            _lastPrefShowPlaylist = prefs.showPlaylist
        }
        _prefsInitialized = true
        activeWaveformStyle = prefs.waveformStyle
        groupsLayout = prefs.groupsLayout
        contentZoom = prefs.contentZoom
        if (waveView) waveView.requestPaint()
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
    border.color: theme.border
    border.width: Tokens.widgetBorder(theme, 1, frameless)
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
        function onWaveformFrameTick() { waveView.requestPaint() }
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
            playlistDrawerItem.opened = true
            creatingPlaylist = true
            confirmDeleteId = ""
            renamingPlaylistId = ""
            musicService.showFeedback(root.tr("music.createPlaylistHint", null, "Crée une playlist (.m3u8) pour y ajouter des pistes."))
            return
        }
        if (targets.length === 1) {
            addTracksToPlaylist(targets[0].id, clean)
            return
        }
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
        closeTrackMenu()
        queuePanelOpen = false
        targetPickerOpen = false
        if (liveBound) musicService.setViewMode(mode)
    }
    function cycleViewModeAction() {
        closeTrackMenu()
        queuePanelOpen = false
        targetPickerOpen = false
        if (liveBound) musicService.cycleViewMode()
    }
    function selectGroupAction(groupKey, groupMeta) { if (liveBound) musicService.selectGroup(groupKey, groupMeta) }
    function openTrackMenu(track, origIdx) {
        if (!liveBound || !track || !track.path) return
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
        closeTrackMenu()
        searchQuery = ""
        addingTracksMode = false
        queuePanelOpen = false
        targetPickerOpen = false
        if (!showSidePlaylist && !showOverlayPlaylist) {
            userToggledPlaylist = true
            playlistOpen = true
        }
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
    function playGroupTracks(groupTracks, startIndex) { if (liveBound) musicService.playGroupTracks(groupTracks, startIndex) }
    function playGroupCard(groupObj) {
        if (!liveBound || !groupObj) return
        if (Array.isArray(groupObj.tracks) && groupObj.tracks.length > 0)
            musicService.playGroupTracks(groupObj.tracks, 0)
        else if (groupObj.key)
            musicService.playGroupByKey(groupObj.key)
    }
    function enqueueGroupTracks(groupTracks) { if (liveBound) musicService.enqueueGroupTracks(groupTracks) }

    function playIndex(idx, startImmediately) { if (liveBound) musicService.playIndex(idx, startImmediately) }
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
        waveView.requestPaint()
    }

    Component.onCompleted: {
        if (liveBound) {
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

            readonly property int pad: root.compactHeight ? 6 : 8
            readonly property real dividerWidth: Math.min(width, 20)
            readonly property real splitSpace: Math.max(0, width - dividerWidth)
            // Lock left column minimum width strictly to fit all main transport + volume controls without clipping
            readonly property real minTransportBarWidth: transportBar.controlsImplicitWidth + 24 + pad
            readonly property real minPlayerWidth: Math.min(minTransportBarWidth, splitSpace)
            readonly property real minPlaylistWidth: Math.min(180, Math.max(0, splitSpace - minPlayerWidth))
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
                        readonly property int baseSz: root.compactHeight ? 38 : (root.height >= 240 ? 60 : 50)
                        readonly property int sz: Math.min(Math.round(baseSz * Math.min(1.45, root.zf)), Math.max(46, Math.floor(root.height * 0.34)))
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
                                mipmap: true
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

                        MouseArea {
                            id: discLocateArea
                            anchors.fill: parent
                            enabled: !root.preview && !!(root.currentTrack && root.currentTrack.path)
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: mouse => root.jumpToCurrentTrackGroup(mouse.button === Qt.RightButton ? "folders" : "")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: root.displayTitle
                                color: root.theme.text
                                font.pixelSize: root.zFont(root.compactHeight ? 13 : 15)
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            MediaCtrlBtn {
                                id: nowPlayingLocateBtn
                                variant: "ghost"
                                btnSize: 32
                                enabled: !root.preview && !!(root.currentTrack && root.currentTrack.path)
                                Accessible.name: root.tr("music.locateAccessible", null, "Ouvrir l’album ou le dossier de la piste en cours")
                                onClicked: root.jumpToCurrentTrackGroup("")
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent
                                        width: 18; height: 18
                                        name: root.viewMode === "folders" ? "folder" : "grid"
                                        ink: nowPlayingLocateBtn.hovered ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                            MediaCtrlBtn {
                                id: nowPlayingFavBtn
                                variant: "ghost"
                                btnSize: 32
                                activeState: root.currentTrackIsFavorite
                                enabled: !root.preview && !!(root.currentTrack && root.currentTrack.path)
                                Accessible.name: root.currentTrackIsFavorite
                                    ? root.tr("music.removeFavorite", null, "Retirer des Favoris")
                                    : root.tr("music.addFavorite", null, "Ajouter aux Favoris")
                                onClicked: if (root.currentTrack && root.currentTrack.path) root.toggleFavoriteTrack(root.currentTrack.path)
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent
                                        width: 18; height: 18
                                        name: root.currentTrackIsFavorite ? "heartFilled" : "heart"
                                        ink: root.currentTrackIsFavorite ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                            MediaCtrlBtn {
                                variant: "ghost"
                                btnSize: 32
                                activeState: root.showSidePlaylist || root.showOverlayPlaylist
                                enabled: !root.preview
                                Accessible.name: root.tr("music.togglePlaylist", null, "Afficher ou masquer la playlist")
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
                                        width: 18; height: 18
                                        name: "playlist"
                                        ink: (root.showSidePlaylist || root.showOverlayPlaylist) ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                        }
                        Item {
                            id: artistAlbumRow
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(18, root.zFont(11) + 7)
                            Text {
                                id: nowPlayingArtistAlbumText
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, Math.max(40, parent.width - (nowPlayingFormatPill.visible ? (nowPlayingFormatPill.implicitWidth + 8) : 0)))
                                text: root.statusMessage.length > 0 ? root.statusMessage : root.displayArtist
                                color: root.statusMessage.length > 0
                                    ? "#ef7777"
                                    : (artistAlbumClickArea.containsMouse ? root.theme.accent : root.theme.muted)
                                font.pixelSize: root.zFont(11)
                                font.underline: artistAlbumClickArea.containsMouse && root.statusMessage.length === 0
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                MouseArea {
                                    id: artistAlbumClickArea
                                    anchors.fill: parent
                                    enabled: !root.preview && root.statusMessage.length === 0 && !!(root.currentTrack && root.currentTrack.path)
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: mouse => root.jumpToCurrentTrackGroup(mouse.button === Qt.RightButton ? "folders" : "")
                                }
                            }
                            // Subtle technical format badge placed directly after artist/album name
                            Rectangle {
                                id: nowPlayingFormatPill
                                visible: root.statusMessage.length === 0 && root.prefs.showFormatBadge && root.formatTag.length > 0
                                anchors.left: nowPlayingArtistAlbumText.right
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                implicitWidth: fmtText.implicitWidth + 10
                                implicitHeight: 16
                                radius: 8
                                color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.65)
                                border.width: 1
                                border.color: Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.72)
                                Text {
                                    id: fmtText
                                    anchors.centerIn: parent
                                    text: root.formatTag
                                    color: root.theme.muted
                                    opacity: 0.85
                                    font.pixelSize: 9
                                    font.bold: false
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }

                // Waveform + Scrubbing zone (extracted component)
                MusicMod.MusicWaveformView {
                    id: waveView
                    host: root
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.compactHeight ? 34 : 48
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
                        visible: !root.preview && (root.totalTracksCount > 0 || root.tracks.length > 0)
                        text: (root.currentIndex >= 0 ? (root.currentIndex + 1) : 0) + " / " + (root.totalTracksCount > 0 ? root.totalTracksCount : root.tracks.length)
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

                // Unified modern media transport + volume bar (extracted component)
                MusicMod.MusicTransportBar {
                    id: transportBar
                    host: root
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.compactHeight ? 44 : 52
                    Layout.minimumWidth: controlsImplicitWidth + 20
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

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            PlayerBtn {
                                visible: root.showOverlayPlaylist
                                btnSize: 27
                                tip: root.tr("music.backToPlayer", null, "Retour au lecteur")
                                onClicked: root.playlistOpen = false
                                contentItem: Item {
                                    IconGlyph { anchors.centerIn: parent; width: 16; height: 16; name: "back"; ink: root.theme.text }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.preview
                                    ? "PLAYLISTS · 4"
                                    : ((root.currentPlaylistName || "PLAYLIST").toUpperCase() + " · " + MusicLogic.formatPlaylistMeta(root.totalTracksCount > 0 ? root.totalTracksCount : root.tracks.length, root.currentPlaylistDuration, ""))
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

                            // D3 compact indexing badge ("24 %") + Stop button right next to playlist title
                            Rectangle {
                                id: indexBadgePill
                                visible: !root.preview && root.indexing
                                Layout.preferredHeight: 22
                                implicitWidth: indexBadgeRow.implicitWidth + 10
                                radius: 11
                                color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                RowLayout {
                                    id: indexBadgeRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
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
                                        font.pixelSize: 10
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        id: deckStopIndexBtn
                                        width: 16; height: 16; radius: 8
                                        color: stopIdxDeckArea.containsMouse ? Qt.rgba(0.94, 0.47, 0.47, 0.25) : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 10; height: 10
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

                            // R2: View mode switcher pill (becomes "← Dossiers" / "← Albums" back button when inside a group)
                            Rectangle {
                                id: viewModePill
                                readonly property bool inGroupBackMode: !root.preview && !!root.activeGroup && root.viewMode !== "tracks"
                                visible: !root.addingTracksMode && (root.preview || root.totalTracksCount > 0 || root.tracks.length > 0 || root.searchQuery.length > 0)
                                Layout.preferredHeight: 30
                                implicitWidth: viewPillRow.implicitWidth + 16
                                radius: 15
                                color: inGroupBackMode
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, viewPillArea.containsMouse ? 0.32 : 0.24)
                                    : (root.viewMode !== "tracks"
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                        : (viewPillArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : "transparent"))
                                border.width: 1
                                border.color: inGroupBackMode
                                    ? root.theme.accent
                                    : (root.viewMode !== "tracks"
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                        : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55))
                                RowLayout {
                                    id: viewPillRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    IconGlyph {
                                        width: 15; height: 15
                                        name: viewModePill.inGroupBackMode
                                            ? "back"
                                            : (root.viewMode === "albums" ? "grid"
                                                : (root.viewMode === "artists" ? "artist"
                                                    : (root.viewMode === "folders" ? "folder" : "playlist")))
                                        ink: (viewModePill.inGroupBackMode || root.viewMode !== "tracks") ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        text: {
                                            void root.activeLocale
                                            return MusicLogic.viewModeShortLabel(root.viewMode, root.i18n)
                                        }
                                        color: (viewModePill.inGroupBackMode || root.viewMode !== "tracks") ? root.theme.accent : root.theme.muted
                                        font.pixelSize: 11
                                        font.bold: viewModePill.inGroupBackMode || root.viewMode !== "tracks"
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
                                        if (mouse.button === Qt.RightButton) {
                                            root.setViewModeAction("tracks")
                                        } else if (viewModePill.inGroupBackMode) {
                                            root.selectGroupAction("")
                                        } else {
                                            root.cycleViewModeAction()
                                        }
                                    }
                                }
                            }

                            // Grid <-> List layout toggle when browsing Albums / Folders
                            Rectangle {
                                id: groupsLayoutToggleBtn
                                visible: !root.addingTracksMode && root.viewMode !== "tracks" && !root.activeGroup && (root.preview || root.totalGroupsCount > 0 || root.groupedCollections.length > 0)
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                radius: 15
                                color: root.groupsLayout === "list"
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                    : (layoutToggleArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.09) : "transparent")
                                border.width: 1
                                border.color: root.groupsLayout === "list"
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.55)
                                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 15; height: 15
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

                            // Content zoom control pill (- / 100% / +) to enlarge covers & text
                            Rectangle {
                                id: zoomControlPill
                                visible: !root.addingTracksMode && !root.compactHeight
                                Layout.preferredHeight: 30
                                implicitWidth: zoomPillRow.implicitWidth + 8
                                radius: 15
                                color: root.contentZoom !== 100
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.14)
                                    : "transparent"
                                border.width: 1
                                border.color: root.contentZoom !== 100
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.50)
                                    : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)
                                RowLayout {
                                    id: zoomPillRow
                                    anchors.centerIn: parent
                                    spacing: 1
                                    Rectangle {
                                        width: 22; height: 24; radius: 12
                                        color: zoomOutArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.12) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "−"
                                            color: root.contentZoom <= 85 ? root.theme.border : root.theme.text
                                            font.pixelSize: 13; font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                        MouseArea {
                                            id: zoomOutArea
                                            anchors.fill: parent
                                            enabled: !root.preview && root.contentZoom > 85
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.stepContentZoomAction(-15)
                                        }
                                    }
                                    Text {
                                        visible: root.contentZoom !== 100
                                        text: root.contentZoom + "%"
                                        color: root.theme.accent
                                        font.pixelSize: 10
                                        font.bold: true
                                        textFormat: Text.PlainText
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !root.preview
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.resetContentZoomAction()
                                        }
                                    }
                                    Rectangle {
                                        width: 22; height: 24; radius: 12
                                        color: zoomInArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.12) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "+"
                                            color: root.contentZoom >= 160 ? root.theme.border : root.theme.text
                                            font.pixelSize: 13; font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                        MouseArea {
                                            id: zoomInArea
                                            anchors.fill: parent
                                            enabled: !root.preview && root.contentZoom < 160
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.stepContentZoomAction(15)
                                        }
                                    }
                                }
                            }

                            // Play Queue ("À suivre") toggle button with live counter badge
                            Rectangle {
                                id: queueToggleBtn
                                visible: !root.preview && !root.addingTracksMode
                                Layout.preferredHeight: 30
                                implicitWidth: queueBtnRow.implicitWidth + 14
                                radius: 15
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
                                        width: 15; height: 15
                                        name: "queue"
                                        ink: (root.queuePanelOpen || root.playQueue.length > 0) ? root.theme.accent : root.theme.muted
                                    }
                                    Text {
                                        visible: root.playQueue.length > 0
                                        text: String(root.playQueue.length)
                                        color: root.theme.accent
                                        font.pixelSize: 11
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
                                visible: !root.addingTracksMode && root.viewMode === "tracks" && (root.preview || root.totalTracksCount > 1 || root.tracks.length > 1 || root.searchQuery.length > 0)
                                Layout.preferredHeight: 30
                                implicitWidth: sortPillRow.implicitWidth + 14
                                radius: 15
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
                                        font.pixelSize: 11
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
                                btnSize: 30
                                enabled: !root.preview
                                activeState: playlistDrawerItem.opened
                                tip: root.tr("music.openDrawerTip", null, "Ouvrir le tiroir des playlists (glisser vers le bas)")
                                onClicked: playlistDrawerItem.opened = !playlistDrawerItem.opened
                                contentItem: Item {
                                    IconGlyph {
                                        anchors.centerIn: parent; width: 17; height: 17
                                        name: playlistDrawerItem.opened ? "up" : "down"
                                        ink: playlistDrawerItem.opened ? root.theme.accent : root.theme.muted
                                    }
                                }
                            }
                        }

                        // D3 thin progress bar right under playlist header
                        Item {
                            id: headerIndexBar
                            visible: !root.preview && root.indexing
                            Layout.fillWidth: true
                            Layout.preferredHeight: 3
                            clip: true
                            Rectangle {
                                anchors.fill: parent
                                radius: 2
                                color: Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                            }
                            Rectangle {
                                id: headerIndexFill
                                height: parent.height
                                radius: 2
                                width: root.indexPercent >= 0 ? Math.max(8, parent.width * (root.indexPercent / 100.0)) : Math.max(32, parent.width * 0.28)
                                x: root.indexPercent >= 0 ? 0 : indetX
                                color: root.theme.accent
                                property real indetX: 0
                                SequentialAnimation on indetX {
                                    running: headerIndexBar.visible && root.indexPercent < 0
                                    loops: Animation.Infinite
                                    NumberAnimation { from: -headerIndexFill.width; to: headerIndexBar.width; duration: 1050; easing.type: Easing.InOutQuad }
                                }
                                Behavior on width { enabled: root.indexPercent >= 0; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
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
                                        text: root.tr("music.searchToAddPlaceholder", null, "Chercher un titre à ajouter…")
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

                    // Quick search bar + batch "+ Tout" button (always visible even with 0 results so user can edit/clear search)
                    RowLayout {
                        id: trackFilterBar
                        visible: !root.preview && !root.addingTracksMode && (!root.compactHeight || root.searchQuery.length > 0)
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
                            id: hdFilterPill
                            visible: root.currentPlaylistId !== "smart:lossless"
                            btnSize: 27
                            activeState: root.hdOnlyFilter
                            caption: "HD"
                            captionSize: 10
                            tip: root.tr("music.hdFilterTip", null, "Filtrer uniquement les pistes Lossless / Hi-Res")
                            onClicked: root.toggleHdFilterAction()
                        }
                        PlayerBtn {
                            id: genreFilterPill
                            visible: root.availableGenres.length > 0 || root.genreFilter.length > 0
                            btnSize: 27
                            activeState: root.genreFilter.length > 0 || root.genrePickerOpen
                            caption: root.genreFilter.length > 0 ? root.genreFilter : root.tr("music.genreFilterAll", null, "Genre")
                            captionSize: 10
                            tip: root.tr("music.genreFilterTip", null, "Filtrer par genre musical")
                            onClicked: {
                                root.queuePanelOpen = false
                                root.targetPickerOpen = false
                                root.genrePickerOpen = !root.genrePickerOpen
                                if (root.genrePickerOpen && root.liveBound) root.musicService.refreshGenres()
                            }
                        }
                        PlayerBtn {
                            id: batchAddFilteredBtn
                            visible: root.searchQuery.length > 0 && root.filteredTracks.length > 0
                            btnSize: 27
                            activeState: true
                            caption: root.tr("music.addAllShownCaption", { count: root.filteredTracks.length }, "+ Tout (" + root.filteredTracks.length + ")")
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
                            active: !root.preview && root.queuePanelOpen
                            sourceComponent: MusicMod.MusicQueuePanel {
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
                                    playlistDrawerItem.opened = true
                                    root.creatingPlaylist = true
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
                            visible: !root.preview && !root.targetPickerOpen && !root.queuePanelOpen && !root.genrePickerOpen && !root.contextTrack && (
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
                                ? root.tr("music.emptyFolderAddMode", null, "Aucune piste disponible dans le dossier musical.\nClique sur « Fichiers… » ou configure un dossier dans Studio.")
                                : root.currentPlaylistEditable
                                    ? root.tr("music.emptyPlaylistHint", null, "Playlist vide. Glisse vers le bas en haut de cette colonne pour ouvrir le tiroir des playlists et ajouter des musiques.")
                                    : root.tr("music.emptyFolderNoAudio", null, "Aucun fichier audio trouvé dans ce dossier.\nConfigure le chemin dans Studio (MP3, FLAC, WAV, OPUS, OGG, ALAC…).")
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            // TOP-DOWN PLAYLIST MANAGEMENT DRAWER (extracted component with lazy sheet Loader)
            MusicMod.MusicPlaylistDrawer {
                id: playlistDrawerItem
                anchors.fill: playlistPane
                host: root
                paneVisible: playlistPane.visible
            }
        }
    }
}

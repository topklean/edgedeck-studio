import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../core"
import "../design" as Design
import "../design/Tokens.js" as Tokens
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

    // Shared synchronized state from profile singleton MusicService (passive demo values in preview)
    readonly property var playlists: liveBound ? musicService.playlists : []
    readonly property var managedPlaylists: liveBound ? musicService.managedPlaylists : []
    readonly property string currentPlaylistId: liveBound ? musicService.currentPlaylistId : ""
    readonly property string currentPlaylistName: liveBound ? musicService.currentPlaylistName : ""
    readonly property bool currentPlaylistEditable: liveBound ? musicService.currentPlaylistEditable : false
    readonly property bool currentPlaylistIsSmart: liveBound ? musicService.currentPlaylistIsSmart : false
    readonly property real currentPlaylistDuration: liveBound ? musicService.currentPlaylistDuration : 0
    readonly property var tracks: liveBound ? musicService.tracks : []
    readonly property int totalTracksCount: liveBound ? musicService.totalTracksCount : (preview ? MusicLogic.demoTracks().length : 0)
    readonly property int loadedTracksCount: liveBound ? musicService.loadedTracksCount : tracks.length
    readonly property int tracksPagesRev: liveBound ? musicService.tracksPagesRev : 0
    readonly property int tracksPageSize: liveBound ? musicService.tracksPageSize : 300
    readonly property int tracksBaseOffset: liveBound ? musicService.tracksBaseOffset : 0
    readonly property string tracksActiveLetter: liveBound ? musicService.tracksActiveLetter : ""
    readonly property bool hasMoreTracks: liveBound ? musicService.hasMoreTracks : false
    readonly property bool loadingTracksView: liveBound ? musicService.loadingTracksView : false
    readonly property bool loadingMoreTracks: liveBound ? musicService.loadingMoreTracks : false
    readonly property bool isIndexedPlaylist: liveBound ? musicService.isIndexedPlaylist : false
    readonly property bool indexing: liveBound ? (musicService.indexing || musicService.enriching) : false
    readonly property int indexPercent: liveBound ? musicService.backgroundPercent : -1
    readonly property string indexShortBadge: liveBound ? musicService.indexShortBadge : ""
    readonly property var indexedGroups: liveBound ? musicService.indexedGroups : []
    readonly property int totalGroupsCount: liveBound ? musicService.totalGroupsCount : 0
    readonly property int loadedGroupsCount: liveBound ? musicService.loadedGroupsCount : indexedGroups.length
    readonly property int groupsPagesRev: liveBound ? musicService.groupsPagesRev : 0
    readonly property int groupsPageSize: liveBound ? musicService.groupsPageSize : 160
    readonly property int groupsBaseOffset: liveBound ? musicService.groupsBaseOffset : 0
    readonly property string groupsActiveLetter: liveBound ? musicService.groupsActiveLetter : ""
    readonly property bool hasMoreGroups: liveBound ? musicService.hasMoreGroups : false
    readonly property bool loadingGroupsView: liveBound ? musicService.loadingGroupsView : false
    readonly property bool loadingMoreGroups: liveBound ? musicService.loadingMoreGroups : false
    readonly property bool loadingGroupDetail: liveBound ? musicService.loadingGroupDetail : false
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
        if (preview) return filteredTracks.length
        if (addingTracksMode) return filteredLibraryTracks.length
        if (isIndexedPlaylist) return totalTracksCount
        return filteredTracks.length
    }
    readonly property int groupsGridCount: {
        if (preview || !isIndexedPlaylist) return groupedCollections.length
        return totalGroupsCount
    }
    readonly property string activeWindowLetter: viewMode === "tracks" ? tracksActiveLetter : groupsActiveLetter
    property bool _restoringScroll: false
    property string _azDragLetter: ""
    readonly property var azLetters: ["#", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    readonly property var indexedGroupTracks: liveBound ? musicService.indexedGroupTracks : []
    readonly property var libraryTracks: liveBound ? musicService.libraryTracks : []
    readonly property var favoritesMap: liveBound ? musicService.favoritesMap : ({})
    readonly property var playQueue: liveBound ? musicService.playQueue : []
    readonly property var activeQueuedTrack: liveBound ? musicService.activeQueuedTrack : null
    readonly property int currentIndex: liveBound ? musicService.currentIndex : -1
    readonly property string sortMode: liveBound ? musicService.sortMode : prefs.sortMode
    readonly property string viewMode: liveBound ? musicService.viewMode : prefs.viewMode
    readonly property string selectedGroupKey: liveBound ? musicService.selectedGroupKey : ""
    readonly property bool shuffle: liveBound ? musicService.shuffle : prefs.shuffle
    readonly property string repeatMode: liveBound ? musicService.repeatMode : prefs.repeatMode
    readonly property var shuffleOrder: liveBound ? musicService.shuffleOrder : []
    readonly property real volumeLevel: liveBound ? musicService.volumeLevel : (prefs.volume / 100.0)
    readonly property bool muted: liveBound ? musicService.muted : false
    readonly property string statusMessage: liveBound ? musicService.statusMessage : ""
    readonly property string feedbackMessage: liveBound ? musicService.feedbackMessage : ""
    readonly property var waveformBars: liveBound ? musicService.waveformBars : MusicLogic.demoWaveform(96)
    readonly property bool waveformLoading: liveBound ? musicService.waveformLoading : false
    readonly property real livePhase: liveBound ? musicService.livePhase : 0
    readonly property real liveLevel: liveBound ? musicService.liveLevel : 0
    readonly property bool isPlaying: liveBound ? musicService.isPlaying : false
    readonly property real durationMs: preview ? 238000 : (liveBound ? musicService.durationMs : 0)
    readonly property real positionMs: {
        if (preview) return 91000
        if (scrubbing && durationMs > 0) return scrubRatio * durationMs
        return liveBound ? musicService.positionMs : 0
    }
    readonly property real progressRatio: {
        if (scrubbing) return scrubRatio
        return durationMs > 0 ? Math.max(0, Math.min(1, positionMs / durationMs)) : 0
    }
    readonly property var currentTrack: preview ? MusicLogic.demoTracks()[0] : (liveBound ? musicService.currentTrack : null)
    readonly property string displayTitle: preview ? "Midnight Pulse" : (liveBound ? musicService.displayTitle : tr("music.noTrackLoaded", null, "Aucune piste chargée"))
    readonly property string displayArtist: preview ? "EdgeDeck Audio · Playlist Studio" : (liveBound ? musicService.displayArtist : tr("music.musicFolderFallback", null, "Dossier musical"))
    readonly property string formatTag: MusicLogic.formatTrackBadge(currentTrack)
    readonly property string currentCoverUrl: preview ? "" : (liveBound ? musicService.currentCoverUrl : "")
    readonly property bool currentTrackIsFavorite: !preview && liveBound && musicService.currentTrackIsFavorite
    readonly property var upNextInfo: {
        if (preview) return MusicLogic.peekNextTrack(MusicLogic.demoTracks(), 0, "all", false, [], [])
        return liveBound ? musicService.upNextInfo : null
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
        if (preview) return MusicLogic.sortTracks(MusicLogic.filterTracks(MusicLogic.demoTracks(), ""), sortMode)
        if (isIndexedPlaylist) return tracks
        return MusicLogic.sortTracks(MusicLogic.filterTracks(tracks, searchQuery), sortMode)
    }
    readonly property var groupedCollections: {
        if (preview) {
            const src = MusicLogic.demoTracks()
            if (viewMode === "albums") return MusicLogic.groupTracksByAlbum(src, searchQuery)
            if (viewMode === "folders") return MusicLogic.groupTracksByFolder(src, searchQuery)
            return []
        }
        if (isIndexedPlaylist && indexedGroups.length > 0) return indexedGroups
        if (viewMode === "albums") return MusicLogic.groupTracksByAlbum(tracks, searchQuery)
        if (viewMode === "folders") return MusicLogic.groupTracksByFolder(tracks, searchQuery)
        return []
    }
    readonly property var activeGroup: {
        void(groupsPagesRev)
        if (viewMode === "tracks" || !selectedGroupKey) return null
        let g = null
        if (isIndexedPlaylist && liveBound) {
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
    onPrefsChanged: {
        if (!_prefsInitialized) {
            splitRatio = prefs.splitRatio
            _prefsInitialized = true
        }
        activeWaveformStyle = prefs.waveformStyle
        groupsLayout = prefs.groupsLayout
        contentZoom = prefs.contentZoom
        if (preview) {
            splitRatio = prefs.splitRatio
            waveCanvas.requestPaint()
        }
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
        if (preview) return (idx >= 0 && idx < filteredTracks.length) ? filteredTracks[idx] : ({})
        if (addingTracksMode) return (idx >= 0 && idx < filteredLibraryTracks.length) ? filteredLibraryTracks[idx] : ({})
        if (isIndexedPlaylist && liveBound) return musicService.trackAt(idx) || ({})
        return (idx >= 0 && idx < filteredTracks.length) ? filteredTracks[idx] : ({})
    }

    function resolveGroupAt(idx) {
        if (preview || !isIndexedPlaylist) return (idx >= 0 && idx < groupedCollections.length) ? groupedCollections[idx] : ({})
        if (liveBound) return musicService.groupAt(idx) || ({})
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
        if (preview || !groupObj || !currentTrack || !currentTrack.path) return false
        const trackPath = String(currentTrack.path || "")
        const trackDir = MusicLogic.parentFolderPath(trackPath).toLowerCase()
        const gDir = String(groupObj.folderPath || "").replace(/\/+$/, "").toLowerCase()
        const mode = groupObj.mode || viewMode
        if (mode === "folders")
            return gDir.length > 0 && trackDir === gDir
        if (gDir.length > 0 && (trackDir === gDir || trackDir.indexOf(gDir + "/") === 0))
            return true
        const norm = s => String(s || "").normalize("NFKD").replace(/[\u0300-\u036f]/g, "").trim().toLowerCase()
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
        } else if (activeGroup && groupDetailTrackList) {
            const saved = musicService.getScrollPosition(currentDetailScrollKey())
            const maxY = Math.max(0, groupDetailTrackList.contentHeight - groupDetailTrackList.height)
            groupDetailTrackList.contentY = Math.min(saved, maxY)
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

    // Synchronize waveform painting, bidirectional virtual paging, A-Z jumps & active track scroll
    Connections {
        target: root.liveBound ? root.musicService : null
        function onWaveformFrameTick() { waveCanvas.requestPaint() }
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
            if (gIdx >= 0 && groupDetailTrackList)
                groupDetailTrackList.positionViewAtIndex(gIdx, ListView.Center)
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
        waveCanvas.requestPaint()
    }

    Component.onCompleted: {
        if (liveBound) {
            if (!musicService.libraryLoaded) musicService.refreshLibrary()
            else Qt.callLater(scrollToActiveTrack)
        }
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
            readonly property real minTransportBarWidth: transportControlsRow.implicitWidth + 24 + pad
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
                        text: root.tr("music.analyzing", null, "Analyse…")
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
                            root.seekTo(targetMs)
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
                            text: {
                                void root.activeLocale
                                return MusicLogic.styleShortLabel(root.activeWaveformStyle, root.i18n)
                            }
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

                // Unified modern media transport + volume bar (split slider strictly clamped so controls never overflow)
                Rectangle {
                    id: transportBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.compactHeight ? 44 : 52
                    Layout.minimumWidth: transportControlsRow.implicitWidth + 20
                    radius: height / 2
                    clip: true
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.58)
                    border.width: 1
                    border.color: Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)

                    RowLayout {
                        id: transportControlsRow
                        anchors.centerIn: parent
                        spacing: root.compactHeight ? 5 : 7

                        // Shuffle (ghost)
                        MediaCtrlBtn {
                            variant: "ghost"
                            btnSize: root.compactHeight ? 34 : 38
                            activeState: root.shuffle
                            enabled: !root.preview
                            Accessible.name: root.tr("music.shuffleAccessible", null, "Lecture aléatoire")
                            onClicked: root.toggleShuffle()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    name: "shuffle"
                                    ink: root.shuffle ? root.theme.accent : root.theme.muted
                                }
                            }
                        }

                        // Previous (subtle circular)
                        MediaCtrlBtn {
                            variant: "subtle"
                            btnSize: root.compactHeight ? 34 : 38
                            enabled: !root.preview && (root.totalTracksCount > 0 || root.tracks.length > 0 || !!root.currentTrack)
                            Accessible.name: root.tr("music.prevAccessible", null, "Piste précédente")
                            onClicked: root.playPrevious()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    name: "prev"
                                    ink: root.theme.text
                                }
                            }
                        }

                        // Play / Pause (primary circular accent)
                        MediaCtrlBtn {
                            variant: "primary"
                            btnSize: root.compactHeight ? 38 : 46
                            enabled: !root.preview && (root.totalTracksCount > 0 || root.tracks.length > 0 || !!root.currentTrack)
                            Accessible.name: root.isPlaying
                                ? root.tr("music.pauseAccessible", null, "Pause")
                                : root.tr("music.playAccessible", null, "Lecture")
                            onClicked: root.togglePlayPause()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: root.compactHeight ? 19 : 22
                                    height: width
                                    name: root.isPlaying ? "pause" : "play"
                                    ink: root.theme.black || "#070a10"
                                }
                            }
                        }

                        // Next (subtle circular)
                        MediaCtrlBtn {
                            variant: "subtle"
                            btnSize: root.compactHeight ? 34 : 38
                            enabled: !root.preview && (root.totalTracksCount > 0 || root.tracks.length > 0 || !!root.currentTrack)
                            Accessible.name: root.tr("music.nextAccessible", null, "Piste suivante")
                            onClicked: root.playNext(false)
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    name: "next"
                                    ink: root.theme.text
                                }
                            }
                        }

                        // Repeat (ghost)
                        MediaCtrlBtn {
                            variant: "ghost"
                            btnSize: root.compactHeight ? 34 : 38
                            activeState: root.repeatMode !== "none"
                            enabled: !root.preview
                            Accessible.name: root.tr("music.repeatAccessible", null, "Répétition")
                            onClicked: root.cycleRepeatMode()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    name: "repeat"
                                    ink: root.repeatMode !== "none" ? root.theme.accent : root.theme.muted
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

                        // Subtle divider between transport and volume
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 20
                            color: root.theme.border
                            opacity: 0.45
                        }

                        // Mute toggle (grouped with playback controls)
                        MediaCtrlBtn {
                            variant: "ghost"
                            btnSize: root.compactHeight ? 32 : 36
                            activeState: root.muted
                            enabled: !root.preview
                            Accessible.name: root.muted
                                ? root.tr("music.unmuteAccessible", null, "Réactiver le son")
                                : root.tr("music.muteAccessible", null, "Couper le son")
                            onClicked: root.toggleMute()
                            contentItem: Item {
                                IconGlyph {
                                    anchors.centerIn: parent
                                    width: 18; height: 18
                                    name: "volume"
                                    level: root.muted ? 0 : root.volumeLevel
                                    ink: root.muted ? "#ef7777" : root.theme.text
                                }
                            }
                        }

                        // Modern inline Volume slider (always fits inside transport bar)
                        Item {
                            id: volSlider
                            Layout.preferredWidth: root.compactHeight ? 62 : 82
                            Layout.preferredHeight: 28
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
                                            : (root.viewMode === "albums" ? "grid" : (root.viewMode === "folders" ? "folder" : "playlist"))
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
                                            : (root.viewMode === "albums"
                                                ? root.tr("music.searchAlbumsPlaceholder", null, "Rechercher un album, artiste, style…")
                                                : root.tr("music.searchTracksPlaceholder", null, "Filtrer les pistes (titre, artiste, FLAC…)"))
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
                                root.dragTrackTo = MusicLogic.dropIndexForY(trackList.contentY + root.dragPointerY, root.trackRowPitch, root.tracks.length)
                            }
                        }

                        ListView {
                            id: trackList
                            visible: root.addingTracksMode || root.viewMode === "tracks"
                            anchors.fill: parent
                            anchors.rightMargin: root.showAzRail ? 20 : 0
                            clip: true
                            spacing: 3
                            interactive: !root.trackDragActive && !root.viewReloadFrozen
                            opacity: root.viewReloadFrozen ? 0.38 : 1.0
                            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.tracksListCount
                            property bool barEngaged: false
                            Timer {
                                id: trackBarHide
                                interval: 450
                                repeat: false
                                onTriggered: trackList.barEngaged = false
                            }
                            onContentYChanged: {
                                if (!root._restoringScroll && root.liveBound && !root.addingTracksMode && root.viewMode === "tracks" && contentHeight > 0) {
                                    root.musicService.saveScrollPosition(root.currentTracksScrollKey(), contentY)
                                }
                                if (contentHeight > height + 1) {
                                    barEngaged = true
                                    trackBarHide.restart()
                                    if (!root._restoringScroll && !root.addingTracksMode && root.isIndexedPlaylist && !root.loadingTracksView) {
                                        root.ensureVisibleTracksLoaded()
                                    }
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
                                readonly property var modelData: {
                                    void(root.tracksPagesRev)
                                    return root.resolveTrackAt(index)
                                }
                                readonly property bool isPlaceholder: !modelData || !modelData.path
                                onIsPlaceholderChanged: if (isPlaceholder) root.ensureTrackForIndex(index)
                                Component.onCompleted: if (isPlaceholder) root.ensureTrackForIndex(index)
                                readonly property int origIdx: modelData.originalIndex !== undefined ? modelData.originalIndex : index
                                readonly property bool isCurrent: root.preview ? (index === 0) : (!root.addingTracksMode && origIdx === root.currentIndex)
                                readonly property bool isDragSource: root.trackDragActive && root.dragTrackFrom === row.origIdx
                                readonly property bool alreadyInPlaylist: root.addingTracksMode && !!(modelData && modelData.path && root.currentTrackPathsSet[modelData.path])
                                readonly property bool isFavorite: !root.preview && MusicLogic.isFavoriteTrack(root.favoritesMap, modelData)
                                width: Math.max(0, trackList.width - 9)
                                height: root.trackRowHeight
                                radius: 5
                                opacity: (isDragSource || isPlaceholder) ? 0.35 : 1.0
                                color: isCurrent
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                    : (!isPlaceholder && rowMouse.containsMouse) ? Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.9) : root.theme.panel
                                border.width: 1
                                border.color: isDragSource ? root.theme.accent : isCurrent ? root.theme.accent : "transparent"

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    enabled: !root.preview && !row.isPlaceholder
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
                                        } else if (row.isCurrent) {
                                            root.togglePlayPause()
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
                                        Layout.preferredWidth: root.zPx(34)
                                        Layout.preferredHeight: root.zPx(34)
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
                                                mipmap: true
                                                cache: true
                                                sourceSize: Qt.size(128, 128)
                                            }
                                        }
                                    }

                                    Item {
                                        visible: !rowThumbBox.visible
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        IconGlyph {
                                            visible: row.isCurrent
                                            anchors.centerIn: parent
                                            width: 16; height: 16
                                            name: root.isPlaying ? "pause" : "play"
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
                                            text: row.modelData.title || row.modelData.fileName || root.tr("music.defaultTrack", null, "Piste")
                                            color: row.isCurrent ? root.theme.accent : root.theme.text
                                            font.pixelSize: root.zFont(12)
                                            font.bold: row.isCurrent
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            visible: !!(row.modelData.artist)
                                            Layout.fillWidth: true
                                            text: row.modelData.artist || ""
                                            color: root.theme.muted
                                            font.pixelSize: root.zFont(10)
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
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: 16
                                        color: queueRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                            : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 18; height: 18
                                            name: "queue"
                                            ink: queueRowArea.containsMouse ? root.theme.accent : root.theme.muted
                                            opacity: queueRowArea.containsMouse || rowMouse.containsMouse ? 0.92 : 0.48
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
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: 16
                                        color: favRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.16)
                                            : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 18; height: 18
                                            name: row.isFavorite ? "heartFilled" : "heart"
                                            ink: row.isFavorite ? root.theme.accent : root.theme.muted
                                            opacity: row.isFavorite ? 1.0 : (favRowArea.containsMouse || rowMouse.containsMouse ? 0.88 : 0.44)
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
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: 16
                                        color: quickAddArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.20)
                                            : "transparent"
                                        border.width: quickAddArea.containsMouse ? 1 : 0
                                        border.color: root.theme.accent
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 18; height: 18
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
                                                    const lbl = row.modelData.title || row.modelData.fileName || root.tr("music.ctxOneTrack", null, "1 piste")
                                                    root.requestAddTracks([row.modelData.path], lbl)
                                                }
                                            }
                                        }
                                    }

                                    // Track context menu button "⋯" (Wave 4 item 9)
                                    Rectangle {
                                        visible: !root.preview && !root.addingTracksMode && !!(row.modelData && row.modelData.path)
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: 16
                                        color: moreRowArea.containsMouse
                                            ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                            : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 19; height: 19
                                            name: "more"
                                            ink: moreRowArea.containsMouse ? root.theme.accent : root.theme.muted
                                            opacity: moreRowArea.containsMouse || rowMouse.containsMouse ? 0.95 : 0.50
                                        }
                                        MouseArea {
                                            id: moreRowArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.openTrackMenu(row.modelData, row.origIdx)
                                        }
                                    }

                                    // Drag-and-drop reorder handle
                                    Item {
                                        id: dragHandle
                                        visible: root.canReorderTracks
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 32
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 18; height: 18
                                            name: "grip"
                                            ink: dragHandleArea.pressed || dragHandleArea.containsMouse ? root.theme.accent : root.theme.muted
                                            opacity: dragHandleArea.pressed || dragHandleArea.containsMouse ? 0.95 : 0.52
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
                                                root.dragTrackTo = MusicLogic.dropIndexForY(trackList.contentY + root.dragPointerY, root.trackRowPitch, root.tracks.length)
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

                                    // Remove button on managed .m3u8 playlists
                                    Item {
                                        visible: !root.preview && !root.addingTracksMode && root.currentPlaylistEditable
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 32
                                        IconGlyph {
                                            anchors.centerIn: parent; width: 18; height: 18; name: "close"
                                            ink: removeTrackArea.containsMouse ? "#ef7777" : root.theme.muted
                                            opacity: removeTrackArea.containsMouse ? 1 : 0.70
                                        }
                                        MouseArea {
                                            id: removeTrackArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.removeTrackFromCurrent(row.origIdx)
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
                                const offset = root.dragTrackTo > root.dragTrackFrom ? (root.trackRowHeight + 1) : -1
                                return idx * root.trackRowPitch + offset - trackList.contentY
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

                        // Albums / Folders cover-art GridView (zoomable covers & text)
                        GridView {
                            id: albumFolderGrid
                            visible: !root.addingTracksMode && root.viewMode !== "tracks" && !root.activeGroup && root.groupsLayout !== "list"
                            anchors.fill: parent
                            anchors.rightMargin: root.showAzRail ? 20 : 0
                            clip: true
                            interactive: !root.viewReloadFrozen
                            opacity: root.viewReloadFrozen ? 0.38 : 1.0
                            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            boundsBehavior: Flickable.StopAtBounds
                            readonly property int targetTileW: Math.max(96, Math.round(118 * root.zf))
                            readonly property int cols: Math.max(1, Math.floor((width - 8) / targetTileW))
                            cellWidth: Math.max(96, Math.floor((width - 8) / cols))
                            cellHeight: cellWidth + root.zPx(38)
                            model: root.groupsGridCount
                            onContentYChanged: {
                                if (!root._restoringScroll && root.liveBound && root.viewMode !== "tracks" && !root.activeGroup && root.groupsLayout !== "list" && contentHeight > 0) {
                                    root.musicService.saveScrollPosition(root.currentGroupsScrollKey(), contentY)
                                }
                                if (!root._restoringScroll && root.isIndexedPlaylist && !root.loadingGroupsView && contentHeight > height + 1) {
                                    root.ensureVisibleGroupsLoaded()
                                }
                            }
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
                                required property int index
                                readonly property var modelData: {
                                    void(root.groupsPagesRev)
                                    return root.resolveGroupAt(index)
                                }
                                readonly property bool isPlaceholder: !modelData || !modelData.key
                                readonly property bool isGroupNow: !isPlaceholder && root.isGroupCurrent(modelData)
                                readonly property bool isGroupPlaying: isGroupNow && root.isPlaying
                                onIsPlaceholderChanged: if (isPlaceholder) root.ensureGroupForIndex(index)
                                Component.onCompleted: if (isPlaceholder) root.ensureGroupForIndex(index)
                                width: albumFolderGrid.cellWidth
                                height: albumFolderGrid.cellHeight
                                opacity: isPlaceholder ? 0.38 : 1.0

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 6
                                    color: !gCell.isPlaceholder && (gCardArea.containsMouse || gCell.isGroupNow)
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, gCell.isGroupNow ? 0.16 : 0.12)
                                        : root.theme.panel
                                    border.width: gCell.isGroupNow ? 1.5 : 1
                                    border.color: !gCell.isPlaceholder && (gCardArea.containsMouse || gCell.isGroupNow) ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.6)

                                    MouseArea {
                                        id: gCardArea
                                        anchors.fill: parent
                                        enabled: !root.preview && !gCell.isPlaceholder
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectGroupAction(gCell.modelData.key, gCell.modelData)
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
                                                    mipmap: true
                                                    cache: true
                                                    sourceSize: Qt.size(512, 512)
                                                    visible: status === Image.Ready
                                                }
                                            }
                                            IconGlyph {
                                                visible: gCoverImg.status !== Image.Ready
                                                anchors.centerIn: parent
                                                width: 30; height: 30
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
                                                width: 30; height: 30; radius: 15
                                                color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.90)
                                                border.width: 1
                                                border.color: hideFolderCardArea.containsMouse ? "#ef7777" : root.theme.border
                                                IconGlyph {
                                                    anchors.centerIn: parent
                                                    width: 16; height: 16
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
                                            // Quick Play/Pause circular badge (synchronized when this album/folder is playing!)
                                            Rectangle {
                                                id: cardPlayBadge
                                                visible: !root.preview && !gCell.isPlaceholder && (gCardArea.containsMouse || gCell.isGroupNow)
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: 5
                                                width: 36; height: 36; radius: 18
                                                color: root.theme.accent
                                                IconGlyph {
                                                    anchors.centerIn: parent
                                                    width: 18; height: 18
                                                    name: gCell.isGroupPlaying ? "pause" : "play"
                                                    ink: root.theme.black || "#070a10"
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (gCell.isGroupNow) root.togglePlayPause()
                                                        else root.playGroupCard(gCell.modelData)
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: gCell.isPlaceholder ? "…" : (gCell.modelData.title || "")
                                            color: root.theme.text
                                            font.pixelSize: root.zFont(11)
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: gCell.isPlaceholder ? "" : ((gCell.modelData.subtitle ? (gCell.modelData.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(gCell.modelData.count, gCell.modelData.totalDuration, ""))
                                            color: root.theme.muted
                                            font.pixelSize: root.zFont(9)
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }
                        }

                        // Albums / Folders horizontal ListView (alternative to cover GridView, zoomable covers & text)
                        ListView {
                            id: albumFolderListView
                            visible: !root.addingTracksMode && root.viewMode !== "tracks" && !root.activeGroup && root.groupsLayout === "list"
                            anchors.fill: parent
                            anchors.rightMargin: root.showAzRail ? 20 : 0
                            clip: true
                            spacing: 4
                            interactive: !root.viewReloadFrozen
                            opacity: root.viewReloadFrozen ? 0.38 : 1.0
                            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.groupsGridCount
                            onContentYChanged: {
                                if (!root._restoringScroll && root.liveBound && root.viewMode !== "tracks" && !root.activeGroup && root.groupsLayout === "list" && contentHeight > 0) {
                                    root.musicService.saveScrollPosition(root.currentGroupsScrollKey(), contentY)
                                }
                                if (!root._restoringScroll && root.isIndexedPlaylist && !root.loadingGroupsView && contentHeight > height + 1) {
                                    root.ensureVisibleGroupsLoaded()
                                }
                            }
                            ScrollBar.vertical: ScrollBar {
                                id: groupListVBar
                                readonly property bool canScroll: size > 0 && size < 0.999
                                visible: canScroll
                                width: 5
                                padding: 0
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    implicitWidth: 4; implicitHeight: 24; radius: 2
                                    color: groupListVBar.pressed ? root.theme.accent : root.theme.muted
                                    opacity: groupListVBar.pressed ? 0.68 : 0.34
                                }
                                background: Item {}
                            }
                            delegate: Rectangle {
                                id: gListRow
                                required property int index
                                readonly property var modelData: {
                                    void(root.groupsPagesRev)
                                    return root.resolveGroupAt(index)
                                }
                                readonly property bool isPlaceholder: !modelData || !modelData.key
                                readonly property bool isGroupNow: !isPlaceholder && root.isGroupCurrent(modelData)
                                readonly property bool isGroupPlaying: isGroupNow && root.isPlaying
                                onIsPlaceholderChanged: if (isPlaceholder) root.ensureGroupForIndex(index)
                                Component.onCompleted: if (isPlaceholder) root.ensureGroupForIndex(index)
                                width: Math.max(0, albumFolderListView.width - 9)
                                height: root.groupListRowHeight
                                radius: 6
                                opacity: isPlaceholder ? 0.38 : 1.0
                                color: !isPlaceholder && (gListArea.containsMouse || isGroupNow)
                                    ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, isGroupNow ? 0.16 : 0.10)
                                    : root.theme.panel
                                border.width: isGroupNow ? 1.5 : 1
                                border.color: !isPlaceholder && (gListArea.containsMouse || isGroupNow) ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.55)

                                MouseArea {
                                    id: gListArea
                                    anchors.fill: parent
                                    enabled: !root.preview && !gListRow.isPlaceholder
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectGroupAction(gListRow.modelData.key, gListRow.modelData)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6; anchors.rightMargin: 8
                                    spacing: 8

                                    Rectangle {
                                        readonly property int covSz: Math.max(32, root.groupListRowHeight - 10)
                                        Layout.preferredWidth: covSz
                                        Layout.preferredHeight: covSz
                                        radius: 5
                                        color: root.theme.surface
                                        clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent
                                            radius: 5
                                            Image {
                                                id: gListCoverImg
                                                anchors.fill: parent
                                                source: !root.preview && gListRow.modelData.coverUrl ? gListRow.modelData.coverUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                smooth: true
                                                mipmap: true
                                                cache: true
                                                sourceSize: Qt.size(256, 256)
                                                visible: status === Image.Ready
                                            }
                                        }
                                        IconGlyph {
                                            visible: gListCoverImg.status !== Image.Ready
                                            anchors.centerIn: parent
                                            width: 20; height: 20
                                            name: root.viewMode === "folders" ? "folder" : "grid"
                                            ink: root.theme.accent
                                            opacity: 0.55
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Text {
                                                Layout.fillWidth: true
                                                text: gListRow.isPlaceholder ? "…" : (gListRow.modelData.title || "")
                                                color: gListRow.isGroupNow ? root.theme.accent : root.theme.text
                                                font.pixelSize: root.zFont(13)
                                                font.bold: true
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                            Rectangle {
                                                visible: !gListRow.isPlaceholder && !!gListRow.modelData.allLossless
                                                implicitWidth: 24; implicitHeight: 15
                                                radius: 4
                                                color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.72)
                                                border.width: 1
                                                border.color: root.theme.border
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "HD"
                                                    color: root.theme.muted
                                                    font.pixelSize: 9
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: gListRow.isPlaceholder ? "" : ((gListRow.modelData.subtitle ? (gListRow.modelData.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(gListRow.modelData.count, gListRow.modelData.totalDuration, ""))
                                            color: root.theme.muted
                                            font.pixelSize: root.zFont(11)
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    // Hide folder button in Folders view (never touches local files)
                                    Rectangle {
                                        visible: !root.preview && !gListRow.isPlaceholder && root.viewMode === "folders" && !!(gListRow.modelData.folderPath)
                                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                                        color: hideListFolderArea.containsMouse ? Qt.rgba(0.94, 0.47, 0.47, 0.16) : "transparent"
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 17; height: 17
                                            name: "eyeOff"
                                            ink: hideListFolderArea.containsMouse ? "#ef7777" : root.theme.muted
                                            opacity: hideListFolderArea.containsMouse || gListArea.containsMouse ? 0.92 : 0.45
                                        }
                                        MouseArea {
                                            id: hideListFolderArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.excludeFolderAction(gListRow.modelData.folderPath)
                                        }
                                    }

                                    // Synchronized Play / Pause button for this album/folder row
                                    Rectangle {
                                        visible: !root.preview && !gListRow.isPlaceholder
                                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                                        color: gListRow.isGroupNow
                                            ? root.theme.accent
                                            : (gListPlayArea.containsMouse ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.22) : root.theme.surface)
                                        border.width: 1
                                        border.color: (gListRow.isGroupNow || gListPlayArea.containsMouse) ? root.theme.accent : root.theme.border
                                        IconGlyph {
                                            anchors.centerIn: parent
                                            width: 17; height: 17
                                            name: gListRow.isGroupPlaying ? "pause" : "play"
                                            ink: gListRow.isGroupNow ? (root.theme.black || "#070a10") : root.theme.accent
                                        }
                                        MouseArea {
                                            id: gListPlayArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (gListRow.isGroupNow) root.togglePlayPause()
                                                else root.playGroupCard(gListRow.modelData)
                                            }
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
                                Layout.preferredHeight: Math.max(54, root.zPx(54))
                                radius: 6
                                color: root.theme.panel
                                border.width: 1
                                border.color: root.theme.border
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 7

                                    Rectangle {
                                        readonly property int detCovSz: Math.max(40, root.zPx(42))
                                        Layout.preferredWidth: detCovSz
                                        Layout.preferredHeight: detCovSz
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
                                            font.pixelSize: root.zFont(12)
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
                                            font.pixelSize: root.zFont(10)
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    PlayerBtn {
                                        id: detailPlayPauseBtn
                                        readonly property bool isDetailCurrent: root.isGroupCurrent(root.activeGroup)
                                        readonly property bool isDetailPlaying: isDetailCurrent && root.isPlaying
                                        btnSize: 34
                                        primary: true
                                        glyph: isDetailPlaying ? "pause" : "play"; glyphSize: 17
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
                                        id: hideGroupFolderBtn
                                        visible: !root.preview && !!(root.activeGroup && root.activeGroup.folderPath)
                                        btnSize: 34
                                        glyph: "eyeOff"; glyphSize: 17
                                        tip: root.tr("music.hideFolderLibraryTip", null, "Masquer ce dossier de la bibliothèque (sans supprimer les fichiers)")
                                        onClicked: if (root.activeGroup && root.activeGroup.folderPath) root.excludeFolderAction(root.activeGroup.folderPath)
                                    }
                                }
                            }

                            ListView {
                                id: groupDetailTrackList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 3
                                interactive: !root.viewReloadFrozen
                                opacity: root.viewReloadFrozen ? 0.38 : 1.0
                                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.activeGroup ? root.activeGroup.tracks : []
                                onContentYChanged: {
                                    if (!root._restoringScroll && root.liveBound && root.activeGroup && contentHeight > 0) {
                                        root.musicService.saveScrollPosition(root.currentDetailScrollKey(), contentY)
                                    }
                                }
                                delegate: Rectangle {
                                    id: gTrackRow
                                    required property int index
                                    required property var modelData
                                    readonly property int origIdx: modelData.originalIndex !== undefined ? modelData.originalIndex : index
                                    readonly property bool isCurrent: !root.preview && !!(root.currentTrack && modelData && root.currentTrack.path === modelData.path)
                                    readonly property bool isFavorite: !root.preview && MusicLogic.isFavoriteTrack(root.favoritesMap, modelData)
                                    width: Math.max(0, ListView.view.width - 6)
                                    height: root.zPx(42)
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
                                            else if (gTrackRow.isCurrent)
                                                root.togglePlayPause()
                                            else if (root.activeGroup && Array.isArray(root.activeGroup.tracks))
                                                root.playGroupTracks(root.activeGroup.tracks, gTrackRow.index)
                                            else
                                                root.playIndex(gTrackRow.origIdx, true)
                                        }
                                        onPressAndHold: root.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 6
                                        spacing: 6
                                        Item {
                                            Layout.preferredWidth: 22
                                            Layout.preferredHeight: 22
                                            IconGlyph {
                                                visible: gTrackRow.isCurrent
                                                anchors.centerIn: parent
                                                width: 15; height: 15
                                                name: root.isPlaying ? "pause" : "play"
                                                ink: root.theme.accent
                                            }
                                            Text {
                                                visible: !gTrackRow.isCurrent
                                                anchors.centerIn: parent
                                                text: (gTrackRow.modelData.trackNumber || 0) > 0 ? String(gTrackRow.modelData.trackNumber) : String(gTrackRow.index + 1)
                                                color: root.theme.muted
                                                font.pixelSize: 11
                                                textFormat: Text.PlainText
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: gTrackRow.modelData.title || gTrackRow.modelData.fileName || root.tr("music.defaultTrack", null, "Piste")
                                            color: gTrackRow.isCurrent ? root.theme.accent : root.theme.text
                                            font.pixelSize: root.zFont(12)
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
                                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                                            color: "transparent"
                                            IconGlyph {
                                                anchors.centerIn: parent; width: 18; height: 18
                                                name: gTrackRow.isFavorite ? "heartFilled" : "heart"
                                                ink: gTrackRow.isFavorite ? root.theme.accent : root.theme.muted
                                                opacity: gTrackRow.isFavorite ? 1.0 : 0.48
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (gTrackRow.modelData && gTrackRow.modelData.path) root.toggleFavoriteTrack(gTrackRow.modelData.path)
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                                            color: "transparent"
                                            IconGlyph { anchors.centerIn: parent; width: 19; height: 19; name: "more"; ink: root.theme.muted }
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

                        // Empty-results message when search returns 0 items (keeps search input visible + 1-tap clear)
                        ColumnLayout {
                            id: searchEmptyState
                            visible: !root.preview && !root.addingTracksMode && !root.viewReloadFrozen && root.searchQuery.length > 0
                                && ((root.viewMode === "tracks" && root.tracksListCount === 0)
                                    || (root.viewMode !== "tracks" && !root.activeGroup && root.groupsGridCount === 0))
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 24, 260)
                            spacing: 6
                            z: 5
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.tr("music.noSearchResults", { query: root.searchQuery }, "Aucun résultat pour « " + root.searchQuery + " »")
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
                                onClicked: { trackFilterInput.text = ""; root.searchQuery = "" }
                            }
                        }

                        // P3: Quick A-Z alphabetical jump rail along the right edge (clickable & touch-draggable)
                        Rectangle {
                            id: azIndexRail
                            visible: root.showAzRail
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: 18
                            z: 6
                            radius: 9
                            color: azRailArea.containsMouse || azRailArea.pressed
                                ? Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.85)
                                : Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.42)
                            border.width: 1
                            border.color: azRailArea.pressed ? root.theme.accent : Qt.rgba(root.borderCol.r, root.borderCol.g, root.borderCol.b, 0.45)

                            Column {
                                anchors.fill: parent
                                anchors.topMargin: 2; anchors.bottomMargin: 2
                                Repeater {
                                    model: root.azLetters
                                    delegate: Item {
                                        required property string modelData
                                        width: azIndexRail.width
                                        height: Math.max(8, (azIndexRail.height - 4) / root.azLetters.length)
                                        readonly property bool isSelected: root._azDragLetter === modelData || (!root._azDragLetter && root.activeWindowLetter === modelData)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: isSelected ? root.theme.accent : root.theme.muted
                                            font.pixelSize: azIndexRail.height < 230 ? 8 : 9
                                            font.bold: isSelected
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: azRailArea
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: Qt.PointingHandCursor
                                function letterAtY(py) {
                                    const ratio = Math.max(0, Math.min(0.9999, py / Math.max(1, height)))
                                    const idx = Math.floor(ratio * root.azLetters.length)
                                    return root.azLetters[Math.max(0, Math.min(root.azLetters.length - 1, idx))]
                                }
                                onPressed: mouse => { root._azDragLetter = letterAtY(mouse.y) }
                                onPositionChanged: mouse => { if (pressed) root._azDragLetter = letterAtY(mouse.y) }
                                onReleased: {
                                    const chosen = root._azDragLetter
                                    root._azDragLetter = ""
                                    if (chosen) root.jumpToLetterAction(chosen)
                                }
                                onCanceled: root._azDragLetter = ""
                            }
                        }

                        // Floating letter loupe bubble while dragging along A-Z rail
                        Rectangle {
                            id: azLoupeBubble
                            visible: root._azDragLetter.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: azIndexRail.left
                            anchors.rightMargin: 10
                            width: 44; height: 44; radius: 22
                            z: 9
                            color: Qt.rgba(root.panelCol.r, root.panelCol.g, root.panelCol.b, 0.94)
                            border.width: 2
                            border.color: root.theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: root._azDragLetter
                                color: root.theme.accent
                                font.pixelSize: 20
                                font.bold: true
                                textFormat: Text.PlainText
                            }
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
                                                : (root.viewMode === "albums"
                                                    ? root.tr("music.loadingAlbums", null, "Chargement des albums…")
                                                    : root.tr("music.loadingTracks", null, "Chargement des pistes…")))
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
                                                asynchronous: true; smooth: true; mipmap: true; cache: true; sourceSize: Qt.size(160, 160)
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
                                            text: root.contextTrack ? (root.contextTrack.title || root.contextTrack.fileName || root.tr("music.defaultTrack", null, "Piste")) : ""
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
                                        tip: root.tr("music.close", null, "Fermer")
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
                                            iconName: "play"; label: root.tr("music.ctxPlayNow", null, "Lire maintenant"); accentInk: true
                                            onTriggered: {
                                                const tr = root.contextTrack; const idx = root.contextTrackIndex
                                                root.closeTrackMenu()
                                                if (idx >= 0 && idx < root.tracksListCount) root.playIndex(idx, true)
                                                else if (tr) root.playQueuedTrack(tr, true)
                                            }
                                        }
                                        CtxActionRow {
                                            iconName: "queue"; label: root.tr("music.ctxPlayNext", null, "Jouer juste après (tête de file)")
                                            onTriggered: { const tr = root.contextTrack; root.closeTrackMenu(); root.enqueueTrackNext(tr) }
                                        }
                                        CtxActionRow {
                                            iconName: "plus"; label: root.tr("music.ctxAddToQueue", null, "Ajouter à la file « À suivre »")
                                            onTriggered: { const tr = root.contextTrack; root.closeTrackMenu(); root.enqueueTrackLast(tr) }
                                        }
                                        CtxActionRow {
                                            iconName: trackContextMenu.ctxFav ? "heartFilled" : "heart"
                                            label: trackContextMenu.ctxFav
                                                ? root.tr("music.removeFavorite", null, "Retirer des Favoris")
                                                : root.tr("music.addFavorite", null, "Ajouter aux Favoris")
                                            accentInk: trackContextMenu.ctxFav
                                            onTriggered: { const tr = root.contextTrack; root.closeTrackMenu(); if (tr && tr.path) root.toggleFavoriteTrack(tr.path) }
                                        }
                                        CtxActionRow {
                                            iconName: "addTracks"; label: root.tr("music.ctxAddToPlaylist", null, "Ajouter à une playlist…")
                                            onTriggered: {
                                                const tr = root.contextTrack
                                                root.closeTrackMenu()
                                                if (tr && tr.path) root.requestAddTracks([tr.path], tr.title || tr.fileName || root.tr("music.ctxOneTrack", null, "1 piste"))
                                            }
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.album)
                                            iconName: "grid"; label: root.tr("music.ctxViewAlbum", { album: root.contextTrack ? (root.contextTrack.album || "") : "" }, "Voir l’album « " + (root.contextTrack ? (root.contextTrack.album || "") : "") + " »")
                                            onTriggered: root.jumpToTrackGroup(root.contextTrack, "albums")
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.path)
                                            iconName: "folder"; label: root.tr("music.ctxViewFolder", null, "Voir le dossier")
                                            onTriggered: root.jumpToTrackGroup(root.contextTrack, "folders")
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.path)
                                            iconName: "spark"; label: root.tr("music.ctxEnrichOnline", null, "Rechercher jaquette & genre en ligne")
                                            onTriggered: if (root.contextTrack && root.contextTrack.path) root.enrichTrackAction(root.contextTrack.path, false)
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.path)
                                            iconName: "eq"; label: root.tr("music.ctxAcoustid", null, "Identifier par empreinte audio (AcoustID)")
                                            onTriggered: if (root.contextTrack && root.contextTrack.path) root.enrichTrackAction(root.contextTrack.path, true)
                                        }
                                        CtxActionRow {
                                            visible: !!(root.contextTrack && root.contextTrack.path && MusicLogic.parentFolderPath(root.contextTrack.path))
                                            iconName: "eyeOff"; label: root.tr("music.ctxHideFolder", null, "Masquer ce dossier (sans supprimer)")
                                            onTriggered: {
                                                const dir = MusicLogic.parentFolderPath(root.contextTrack.path)
                                                root.excludeFolderAction(dir)
                                            }
                                        }
                                        CtxActionRow {
                                            visible: root.currentPlaylistEditable && root.contextTrackIndex >= 0
                                            iconName: "trash"; label: root.tr("music.ctxRemoveFromPlaylist", null, "Retirer de cette playlist"); danger: true
                                            onTriggered: {
                                                const idx = root.contextTrackIndex
                                                root.closeTrackMenu()
                                                root.removeTrackFromCurrent(idx)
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
                                        text: root.tr("music.queueHeading", { count: root.playQueue.length }, "FILE « À SUIVRE » · " + root.playQueue.length)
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
                                        caption: root.tr("music.queueClearCaption", null, "Vider")
                                        tip: root.tr("music.queueClearTip", null, "Vider la file d'attente")
                                        onClicked: root.clearQueue()
                                    }
                                    PlayerBtn {
                                        btnSize: 24
                                        glyph: "close"; glyphSize: 13
                                        tip: root.tr("music.queueCloseTip", null, "Fermer la file")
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
                                                    text: qRow.modelData.title || qRow.modelData.fileName || root.tr("music.defaultTrack", null, "Piste")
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
                                                tip: root.tr("music.queueMoveUpTip", null, "Monter dans la file")
                                                onClicked: root.moveQueueAt(qRow.index, qRow.index - 1)
                                                contentItem: Item {
                                                    IconGlyph { anchors.centerIn: parent; width: 12; height: 12; name: "up"; ink: root.theme.muted }
                                                }
                                            }
                                            PlayerBtn {
                                                visible: qRow.index + 1 < root.playQueue.length
                                                btnSize: 22
                                                tip: root.tr("music.queueMoveDownTip", null, "Descendre dans la file")
                                                onClicked: root.moveQueueAt(qRow.index, qRow.index + 1)
                                                contentItem: Item {
                                                    IconGlyph { anchors.centerIn: parent; width: 12; height: 12; name: "down"; ink: root.theme.muted }
                                                }
                                            }
                                            PlayerBtn {
                                                btnSize: 22
                                                tip: root.tr("music.queueRemoveTip", null, "Retirer de la file")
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
                                    text: root.tr("music.queueEmpty", null, "File vide.\nClic sur l’icône file d’une piste pour l’ajouter à la suite (clic droit : jouer juste après).")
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
                                        text: root.tr("music.addTargetHeading", { label: root.pendingAddLabel }, "Ajouter « " + root.pendingAddLabel + " » à :")
                                        color: root.theme.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    PlayerBtn {
                                        btnSize: 24
                                        tip: root.tr("music.cancel", null, "Annuler")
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
                                    caption: root.tr("music.createNewPlaylistBtn", null, "+ Créer une nouvelle playlist")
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
                                ? root.tr("music.emptyFolderAddMode", null, "Aucune piste disponible dans le dossier musical.\nClique sur « Fichiers… » ou configure un dossier dans Studio.")
                                : root.currentPlaylistEditable
                                    ? root.tr("music.emptyPlaylistHint", null, "Playlist vide. Glisse vers le bas en haut de cette colonne pour ouvrir le tiroir des playlists et ajouter des musiques.")
                                    : root.tr("music.emptyFolderNoAudio", null, "Aucun fichier audio trouvé dans ce dossier.\nConfigure le chemin dans Studio (MP3, FLAC, WAV, OPUS, OGG, ALAC…).")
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
                                    text: root.tr("music.playlistsHeading", { count: root.playlists.length }, "PLAYLISTS · " + root.playlists.length)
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
                                    tip: root.tr("music.newPlaylistTip", null, "Nouvelle playlist (.m3u8)")
                                    onClicked: {
                                        root.creatingPlaylist = !root.creatingPlaylist
                                        root.confirmDeleteId = ""
                                        if (root.creatingPlaylist) newPlaylistInput.forceActiveFocus()
                                    }
                                }

                                PlayerBtn {
                                    btnSize: 26
                                    glyph: "refresh"; glyphSize: 14
                                    tip: root.tr("music.refreshLibraryTip", null, "Actualiser la bibliothèque")
                                    onClicked: root.refreshLibrary()
                                }

                                PlayerBtn {
                                    btnSize: 26
                                    glyph: "up"; glyphSize: 14
                                    glyphColor: root.theme.text
                                    tip: root.tr("music.closeDrawerTip", null, "Fermer le tiroir")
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
                                            text: root.tr("music.newPlaylistPlaceholder", null, "Nom de la playlist (.m3u8)…")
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
                                    tip: root.tr("music.createPlaylistTip", null, "Créer la playlist")
                                    onClicked: {
                                        const name = newPlaylistInput.text.trim()
                                        if (name.length > 0) {
                                            root.createPlaylistAction(name)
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
                                    width: Math.max(0, drawerPlaylistList.width - 9)
                                    height: 46
                                    radius: 5
                                    color: active
                                        ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18)
                                        : plItemMouse.containsMouse ? root.theme.surface : Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.52)
                                    border.width: 1
                                    border.color: (active || isRenaming) ? root.theme.accent : "transparent"

                                    MouseArea {
                                        id: plItemMouse
                                        anchors.fill: parent
                                        enabled: !plItem.isRenaming
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectPlaylist(plItem.modelData.id)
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
                                            tip: root.tr("music.confirmRenameTip", null, "Valider le renommage")
                                            onClicked: root.commitRenamePlaylist(plItem.modelData.id, renamePlInput.text)
                                        }
                                        PlayerBtn {
                                            btnSize: 25
                                            glyph: "close"; glyphSize: 13
                                            tip: root.tr("music.cancel", null, "Annuler")
                                            onClicked: root.renamingPlaylistId = ""
                                        }
                                    }

                                    // Standard playlist card row
                                    RowLayout {
                                        visible: !plItem.isRenaming
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 6
                                        spacing: 4

                                        IconGlyph {
                                            width: 17; height: 17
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
                                            btnSize: 32
                                            glyph: "addTracks"; glyphSize: 17; glyphColor: root.theme.accent
                                            tip: root.tr("music.addTracksToPlaylistTip", null, "Ajouter des pistes à cette playlist")
                                            onClicked: root.openBuiltInTrackPickerFor(plItem.modelData.id)
                                        }

                                        // Rename inline (managed playlists other than Favoris)
                                        PlayerBtn {
                                            visible: plItem.isManaged && !plItem.isFavorites && !plItem.confirmingDelete
                                            btnSize: 32
                                            glyph: "edit"; glyphSize: 17
                                            tip: root.tr("music.renamePlaylistTip", null, "Renommer la playlist")
                                            onClicked: {
                                                root.confirmDeleteId = ""
                                                root.renamingPlaylistId = plItem.modelData.id
                                            }
                                        }

                                        // Duplicate playlist (available on folder, external & managed playlists)
                                        PlayerBtn {
                                            visible: !plItem.confirmingDelete
                                            btnSize: 32
                                            glyph: "copy"; glyphSize: 17
                                            tip: root.tr("music.duplicatePlaylistTip", null, "Dupliquer en playlist .m3u8")
                                            onClicked: root.duplicatePlaylistAction(plItem.modelData.id)
                                        }

                                        // Delete this custom playlist (clear 2-step pill confirmation, never touches audio files)
                                        PlayerBtn {
                                            visible: plItem.isManaged
                                            btnSize: 32
                                            implicitWidth: plItem.confirmingDelete ? 68 : 32
                                            danger: plItem.confirmingDelete
                                            glyph: plItem.confirmingDelete ? "" : "trash"
                                            glyphSize: 17
                                            caption: plItem.confirmingDelete ? root.tr("music.deleteConfirmCaption", null, "Suppr. ?") : ""
                                            captionSize: 10
                                            tip: plItem.confirmingDelete
                                                ? root.tr("music.deleteConfirmTip", null, "Cliquer pour supprimer la playlist")
                                                : root.tr("music.deletePlaylistTip", null, "Supprimer la playlist")
                                            onClicked: {
                                                if (plItem.confirmingDelete) {
                                                    root.deleteManagedPlaylist(plItem.modelData.id)
                                                } else {
                                                    root.renamingPlaylistId = ""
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

import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../modules/audio" as Audio
import QtCore as Core
import "../core"
import "../core/VideoPan.js" as Pan
import "../modules/twitch" as Twitch
import "../design/Tokens.js" as Tokens

Item {
    id: page
    required property var audioRouting
    required property string widgetId
    required property var sharedFavorites
    property var coreDaemon: null
    // Module interfaces: one visual instance per existing controller.
    property alias stateWorker: favorites.stateWorker
    readonly property bool canUpdateFavorites: favorites.canUpdate
    readonly property bool favoritesAvailable: !!sharedFavorites && sharedFavorites.stateAvailable
    property alias audioController: audio
    readonly property var playbackController: playback
    property alias mediaController: playback.mediaController
    property alias volumePreferences: audioPrefs
    property alias chatMessages: chat.chatMessages
    property alias chatStatus: chat.chatStatus
    property alias pinnedMessage: chat.pinnedMessage
    property alias ownChannel: chat.ownChannel
    function pinChatMessage(sender, body, systemMessage, noticeColor) {
        chat.pinMessage(sender, body, systemMessage, noticeColor, false)
    }
    function clearPinnedMessage() { chat.clearPinnedMessage() }
    property alias desiredChat: chat.desiredChat
    property alias toolbarItem: toolbar
    property alias video: playerPane.output
    property alias videoPan: playerPane.panGesture
    property alias videoPinch: playerPane.pinchHandler
    property alias chooser: toolbar.chooserControl
    property alias playButton: toolbar.playControl
    property alias muteButton: toolbar.muteControl
    property alias zoomButton: toolbar.zoomControl
    property alias chatButton: toolbar.chatControl
    property alias detailsButton: toolbar.detailsControl
    property alias toolbarBackground: toolbar.backgroundArea
    property alias login: toolbarDetails.loginField
    property alias qualityBox: toolbarDetails.qualityControl
    property alias volume: toolbarDetails.volumeControl
    property alias chatGestures: chatPane.gestures
    readonly property bool chatKeyboardVisible: chatPane.keyboardVisible
    property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property bool twitchToolbarShowBorder: true
    property int twitchToolbarOpacity: 90
    property bool twitchToolbarEnabled: true
    property var twitchToolbarPreview: null
    property bool toolbarConfigReady: false
    onTwitchToolbarShowBorderChanged: refreshToolbarAppearance()
    onTwitchToolbarOpacityChanged: refreshToolbarAppearance()
    onTwitchToolbarEnabledChanged: refreshToolbarAppearance()
    onTwitchToolbarPreviewChanged: refreshToolbarAppearance()
    onThemeChanged: refreshToolbarAppearance()
    onLatencyProfileChanged: refreshToolbarAppearance()
    function refreshToolbarAppearance() {
        if (!toolbarConfigReady) return
        if (!twitchToolbarEnabled) {
            favoritesOpen = false
            closeToolbarDetails()
            toolbarRevealed = false
        } else toolbarRevealed = true
        // Restart even if already revealed and toolbarAutoHide did not change.
        syncToolbarTimeout()
    }
    function shade(original,role) { return Tokens.shade(theme, original, role) }
    property bool activePage: false
    property var navigation: null
    property var twitchAccount: null
    property string twitchAccountId: ""
    property string ownChatAccountId: ""
    readonly property string resolvedAccountId: {
        if (twitchAccount) twitchAccount.revision
        if (!twitchAccount) return ""
        if (typeof twitchAccount.effectiveAccountId === "function")
            return twitchAccount.effectiveAccountId(twitchAccountId)
        return twitchAccount.info && twitchAccount.info.user_id ? twitchAccount.info.user_id : ""
    }
    readonly property var resolvedAccount: {
        if (twitchAccount) twitchAccount.revision
        if (!twitchAccount) return null
        if (typeof twitchAccount.effectiveAccount === "function")
            return twitchAccount.effectiveAccount(twitchAccountId)
        return twitchAccount.info || null
    }
    readonly property bool accountChanging: twitchAccount ? twitchAccount.changing : false
    property string ownChatChannel: ""
    property var ownChatModel
    property string ownChatStatus: ""
    property bool favoritesOpen: false
    property alias channels: favorites.channels
    property alias orderedChannels: favorites.orderedChannels
    property alias profiles: favorites.profiles
    property alias profileStatusValid: favorites.profileStatusValid
    property alias selected: favorites.selected
    property alias playbackChannel: favorites.playbackChannel
    readonly property string chatChannel: playbackChannel || selected
    property alias notice: favorites.notice
    function profileName(channel) { return favorites.profileName(channel) }
    function profileAvatar(channel) { return favorites.profileAvatar(channel) }
    function profileOffline(channel) { return favorites.profileOffline(channel) }
    function profileLive(channel) { return favorites.profileLive(channel) }
    function refreshProfiles(periodic) { favorites.refreshProfiles(periodic) }
    function requestLive(channel) {
        return canUpdateFavorites && channels.includes(channel) && profileLive(channel)
            && updateState("select", channel) === true
    }
    function requestExternalLive(channel) {
        if (!channel || typeof channel !== "string" || !/^[a-z0-9_]{1,25}$/.test(channel)) return false
        quality = "best"
        qualityBox.currentIndex = 4
        startPlayback(false, channel)
        return true
    }
    function updateState(action, value) { return favorites.updateState(action, value) }

    Twitch.TwitchFavoritesController {
        id: favorites
        widgetId: page.widgetId
        settingsLocation: audioPrefs.location
        sharedState: page.sharedFavorites
        activePage: page.activePage
        inOverview: !!(page.navigation && page.navigation.inOverview)
        wantPlayback: page.wantPlayback
        onStateApplied: login.clear()
        onRemovalOptOutConfirmed: page.navigation.deletionDialog.store.setGlobal("confirmDeletion", false)
        onPlayRequested: resume => {
            if (!resume) {
                page.quality = "best"
                qualityBox.currentIndex = 4
            }
            page.startPlayback(resume, favorites.playbackChannel)
        }
    }
    Connections { target: page; function onPlaybackChannelChanged() { page.resetVideoPan() }
        function onChatChannelChanged() { if (chatGestures) chatGestures.resetTail() } }
    property string quality: "best"
    property string latencyProfile: "low"
    property alias appliedLatencyProfile: playback.appliedLatencyProfile
    property alias resolving: playback.resolving
    property alias relayActive: playback.relayActive
    property alias directFallback: playback.directFallback
    property alias relayBps: playback.relayBps
    property alias attemptStarted: playback.attemptStarted
    property alias sourceStarted: playback.sourceStarted
    property alias frameStarted: playback.frameStarted
    property alias waitingForFrame: playback.waitingForFrame
    property alias playingStarted: playback.playingStarted
    property alias sinkEvents: playback.sinkEvents
    property alias loggedPlaying: playback.loggedPlaying
    property alias loggedLoaded: playback.loggedLoaded
    property alias actualQuality: playback.actualQuality
    property alias videoStatus: playback.videoStatus
    property alias wantPlayback: playback.wantPlayback
    property alias retryCount: playback.retryCount
    function startPlayback(keepMute, channel) {
        favorites.cancelResume()
        // Quality changes and retries keep their existing playback target.
        const target = channel || (keepMute && wantPlayback ? playbackChannel : selected)
        if (!target) return
        playbackChannel = target
        playback.startPlayback(keepMute)
    }
    function stopPlayback() { playback.stopPlayback() }
    property bool light: false
    property bool zoomed: false
    // Zero selects the original fit/cover preset. Positive factors are relative
    // to the full-image fit. The button still switches between the two presets.
    property real pinchFactor: 0
    property bool applyingPinch: false
    onZoomedChanged: if (!applyingPinch) resetVideoPan()
    function resetVideoPan() {
        if (playerPane) playerPane.pinchSession = false
        pinchFactor = 0
        if (videoPan) videoPan.reset()
    }
    function applyPinch(delta, center) {
        if (!playerPane.pinchSession || !playerPane.videoReady || !activePage) return
        const w = playerPane.width, h = playerPane.height
        const sw = video.sourceRect.width, sh = video.sourceRect.height
        const factor = pinchFactor > 0 ? pinchFactor : Pan.presetFactor(w, h, sw, sh, zoomed)
        const next = Pan.pinchStep(w, h, sw, sh, factor, delta,
            videoPan.offsetX, videoPan.offsetY, center.x, center.y)
        if (!next) return
        applyingPinch = true
        pinchFactor = next.factor
        zoomed = next.factor > 1
        applyingPinch = false
        videoPan.offsetX = next.offsetX
        videoPan.offsetY = next.offsetY
    }
    // Keep the user's split independent of zoom and display mode.
    // Canvas uses logical units (1280 x 360), scaled to the physical screen.
    property real splitRatio: 0.68
    property bool chatVisible: true
    property bool toolbarRevealed: true
    property bool toolbarDetailsOpen: false
    readonly property bool toolbarPinned: chatVisible && toolbar.chatAnchored
    readonly property bool toolbarShown: twitchToolbarEnabled && activePage && !(navigation && navigation.inOverview) && (toolbarRevealed || toolbarPinned)
    readonly property bool toolbarBusy: twitchToolbarPreview !== null || favoritesOpen || toolbarDetailsOpen || qualityBox.popup.visible
        || volume.pressed || chooser.down || playButton.down || muteButton.down
        || zoomButton.down || chatButton.down || detailsButton.down
        || videoPan.tracking || videoPinch.active || splitDrag.pressed || hiddenChatNavigation.dragging || toolbarBackground.pressed || toolbar.movePressed
    function closeToolbarDetails() {
        login.focus = false
        qualityBox.popup.close()
        toolbarDetailsOpen = false
    }
    function toggleToolbarDetails() {
        favoritesOpen = false
        if (toolbarDetailsOpen) closeToolbarDetails()
        else toolbarDetailsOpen = true
    }
    function videoTapped() {
        if (!twitchToolbarEnabled || !activePage || (navigation && navigation.inOverview)) return
        if (favoritesOpen || toolbarDetailsOpen) {
            favoritesOpen = false
            closeToolbarDetails()
            return
        }
        if (!toolbarPinned) toolbarRevealed = !toolbarRevealed
    }
    onChatVisibleChanged: toolbarRevealed = true
    onToolbarPinnedChanged: toolbarRevealed = true
    Connections {
        target: page.navigation
        function onInOverviewChanged() {
            if (page.navigation.inOverview) {
                page.favoritesOpen = false
                page.closeToolbarDetails()
            } else if (page.activePage) page.toolbarRevealed = true
        }
    }
    readonly property bool toolbarAutoHide: toolbarShown && !toolbarBusy && !toolbarPinned
    function expireToolbar() {
        if (toolbarAutoHide) toolbarRevealed = false
    }
    // Explicitly re-arm after each interaction, including a canceled grab.
    function syncToolbarTimeout() {
        if (!toolbarTimeout) return
        if (toolbarAutoHide) toolbarTimeout.restart()
        else toolbarTimeout.stop()
    }
    onToolbarAutoHideChanged: syncToolbarTimeout()
    Timer {
        id: toolbarTimeout
        interval: 1500; repeat: false
        onTriggered: page.expireToolbar()
    }
    function iconSource(glyph) {
        return Qt.resolvedUrl("icons/" + Tokens.iconPath(theme, glyph))
    }
    readonly property real dividerWidth: Math.min(width, 24)
    readonly property real splitSpace: Math.max(0, width - dividerWidth)
    readonly property real minVideoWidth: Math.min(240, splitSpace * 0.40)
    readonly property real minChatWidth: Math.min(180, splitSpace * 0.45)
    readonly property real maxVideoWidth: Math.max(minVideoWidth, splitSpace - minChatWidth)
    readonly property real splitVideoWidth: Math.max(minVideoWidth,
        Math.min(maxVideoWidth, Math.round(splitRatio * splitSpace)))
    readonly property real videoPaneWidth: chatVisible ? splitVideoWidth : Math.max(0, width)
    // Keep the hidden chat at its original layout width so history and scroll
    // do not collapse into a zero-width ListView while messages still arrive.
    readonly property real chatPaneWidth: Math.max(0, splitSpace - splitVideoWidth)
    function resizeSplit(newWidth) {
        if (!chatVisible || splitSpace <= 0) return
        splitRatio = Math.max(minVideoWidth, Math.min(maxVideoWidth, newWidth)) / splitSpace
    }
    function setChatVisible(enabled) {
        if (chatVisible === enabled) return
        favoritesOpen = false
        closeToolbarDetails()
        // A geometry change must not complete an old swipe/pinch. Preserve
        // the zoom factor; the existing limit bindings clamp the offsets.
        playerPane.pinchSession = false
        videoPan.finishGesture(true)
        chatVisible = enabled
    }
    readonly property int controlHeight: light ? 26 : 30
    readonly property int gap: light ? 3 : 5
    property string script: Quickshell.shellDir + "/backend/native_favorites.py"

    // Persist only the volume, never the temporary mute state.
    Core.Settings {
        id: audioPrefs
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericConfigLocation).toString()
                  + "/edge-deck/audio.ini"
        category: "Favorites"
    }
    function normalizedVolume(raw) {
        if (raw === null || raw === undefined || raw === "") return 0.5
        const n = Number(raw)
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0.5
    }
    function saveVolume(level) {
        audio.volume = normalizedVolume(level)
        audioPrefs.setValue("volume", audio.volume)
    }

    function canRemoveFavorite(channel) {
        return activePage && enabled && visible && navigation && !navigation.inOverview &&
               favorites.canRemove(channel)
    }
    function requestFavoriteRemoval(channel) {
        if (canRemoveFavorite(channel) && navigation.deletionDialog)
            navigation.deletionDialog.favorite(page, channel)
    }
    function removeFavorite(channel, remember) {
        if (!canRemoveFavorite(channel)) return
        favorites.removeFavorite(channel, remember)
    }
    onActivePageChanged: {
        if (!activePage) {
            toolbarDetailsOpen = false
            favoritesOpen = false
            if (login) login.focus = false
            if (qualityBox && qualityBox.popup) qualityBox.popup.close()
        } else {
            toolbarRevealed = true
        }
    }
    Component.onCompleted: {
        toolbarConfigReady = true
        syncToolbarTimeout()
        audio.volume = normalizedVolume(audioPrefs.value("volume", 0.5))
        // DashboardStore appends widgets before restoring currentPage.
        Qt.callLater(favorites.initialize)
    }
    Audio.RoutedAudioOutput { route: page.audioRouting.routeFor(page.widgetId); id: audio; volume: 0.50; routingService: page.audioRouting; widgetId: page.widgetId; volumeWriter: level => page.saveVolume(level) }
    Twitch.TwitchPlaybackController {
        id: playback
        i18n: page.i18n
        selected: page.playbackChannel
        quality: page.quality
        latencyProfile: page.latencyProfile
        widgetId: page.widgetId
        script: page.script
        audio: page.audioController
        video: page.video
        onFrameConfirmed: favorites.rememberPlayback()
    }

    Twitch.TwitchPlayerView { id: playerPane; page: parent }
    // One floating row, independent of VideoOutput and chat geometry.
    Twitch.TwitchToolbar { id: toolbar; page: parent }
    // Menu dismissal consumes the first outside tap, without activating video,
    // chat links, splitter or toolbar commands. Menus remain above this layer.
    MouseArea {
        id: detailsDismissArea
        anchors.fill: parent
        z: 7.5
        visible: page.toolbarShown && page.toolbarDetailsOpen
        enabled: visible
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: page.closeToolbarDetails()
    }
    Twitch.TwitchSettings { id: toolbarDetails; page: parent }
    Twitch.TwitchFavorites { id: favoritesMenu; page: parent }
    // Remains swipeable in video-only mode, even with the toolbar hidden.
    Rectangle {
        id: hiddenChatNavigation
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 8; bottomMargin: 8 }
        z: 6; width: 82; height: 34; radius: 8
        visible: !page.chatVisible && page.activePage && page.navigation !== null && !page.navigation.inOverview
        readonly property bool dragging: navigationSurface.pressed
        readonly property color surfaceTone: page.shade("#192437","surface")
        color: page.toolbarShown ? Qt.rgba(surfaceTone.r, surfaceTone.g, surfaceTone.b, 0.90) : "transparent"
        Text { anchors.centerIn: parent; visible: page.toolbarShown; text: "↔ Pages"; font.pixelSize: 12; color: page.shade("#e2edf9","text") }
        Rectangle {
            anchors.centerIn: parent; width: 38; height: 4; radius: 2; visible: !page.toolbarShown
            color: page.shade("#e2edf9","text")
            opacity: (!page.navigation || page.navigation.chromeIndicatorsVisible !== false) ? 0.55 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
        SwipeSurface { id: navigationSurface; navigation: page.navigation }
    }
    Item {
        id: divider
        anchors { left: playerPane.right; top: parent.top; bottom: parent.bottom }
        width: page.dividerWidth
        visible: page.chatVisible; enabled: page.chatVisible
        z: 5
        Rectangle {
            anchors.centerIn: parent
            width: splitDrag.pressed ? 3 : 1
            height: parent.height
            color: splitDrag.pressed ? page.shade("#63e6e2","accent") : page.shade("#304158","border")
            opacity: splitDrag.pressed ? 1 : 0.6
        }
        Rectangle {
            anchors.centerIn: parent
            width: 10; height: 44; radius: 5
            color: splitDrag.pressed ? page.shade("#63e6e2","accent") : page.shade("#40516a","border")
            Column {
                anchors.centerIn: parent; spacing: 4
                Repeater {
                    model: 3
                    Rectangle { width: 4; height: 4; radius: 2; color: splitDrag.pressed ? page.shade("#091019","bg") : page.shade("#c4d2e5","text") }
                }
            }
        }
        MouseArea {
            id: splitDrag
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            preventStealing: false
            cursorShape: Qt.SplitHCursor
            property real grabOffset: 0
            onPressed: mouse => {
                // Use page coordinates, not local coordinates of the moving divider.
                grabOffset = mapToItem(page, mouse.x, mouse.y).x - page.videoPaneWidth
            }
            onPositionChanged: mouse => {
                if (pressed && page.activePage)
                    page.resizeSplit(mapToItem(page, mouse.x, mouse.y).x - grabOffset)
            }
            onDoubleClicked: page.splitRatio = 0.68
        }
    }
    Twitch.TwitchChatController {
        id: chat
        coreDaemon: page.coreDaemon
        i18n: page.i18n
        selected: page.chatChannel
        ownChatChannel: page.ownChatChannel
        accountId: page.resolvedAccountId
        ownChatAccountId: page.ownChatAccountId
        activePage: page.activePage
        wantPlayback: page.wantPlayback
        accountChanging: page.accountChanging
        fallbackColor: page.shade("#b7a0ff", "secondary")
    }
    Twitch.TwitchChat { id: chatPane; page: parent }
    readonly property var favoriteDrawer: quickFavorites
    Twitch.TwitchFavoriteDrawer {
        id: quickFavorites
        page: parent
        anchors.fill: chatPane
        z: 10
    }
}

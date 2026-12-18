import QtQml
import QtCore as Core

// Local playback intent and preferences; favorites and profiles belong to the shell.
QtObject {
    id: controller
    required property var sharedState
    required property bool activePage
    required property bool inOverview
    required property bool wantPlayback
    required property string widgetId
    required property url settingsLocation
    signal stateApplied()
    signal playRequested(bool resume)
    signal removalOptOutConfirmed()

    // Compatibility alias for the historical page only.
    readonly property var stateWorker: sharedState ? sharedState.stateWorker : null
    readonly property bool canUpdate: !!sharedState && sharedState.canUpdate()
    readonly property var channels: sharedState ? sharedState.channels : []
    readonly property var orderedChannels: sharedState ? sharedState.orderedChannels : []
    readonly property var profiles: sharedState ? sharedState.profiles : ({})
    readonly property bool profileStatusValid: sharedState ? sharedState.profileStatusValid : false
    readonly property string notice: sharedState ? sharedState.notice : "Favoris indisponibles"
    readonly property string selected: sharedState ? sharedState.selected : ""
    property string playbackChannel: ""
    property bool startupPending: false
    property bool initialized: false
    property string removalOptOut: ""
    function profileName(channel) { return sharedState ? sharedState.profileName(channel) : channel }
    function profileAvatar(channel) { return sharedState ? sharedState.profileAvatar(channel) : "" }
    function profileOffline(channel) { return sharedState ? sharedState.profileOffline(channel) : false }
    function profileLive(channel) { return sharedState ? sharedState.profileLive(channel) : false }
    function refreshProfiles(periodic) { if (sharedState) sharedState.refreshProfiles(periodic) }

    readonly property Core.Settings playbackPrefs: Core.Settings {
        location: controller.settingsLocation
        category: "TwitchPlayback"
    }
    function rememberPlayback() {
        if (playbackChannel && playbackPrefs.value(widgetId, "") !== playbackChannel) {
            playbackPrefs.setValue(widgetId, playbackChannel)
            playbackPrefs.sync()
        }
    }
    function cancelResume() { startupPending = false }
    property var boundService: null
    function bindService() {
        if (boundService && typeof boundService.detach === "function") boundService.detach(controller)
        boundService = sharedState
        if (!boundService) return
        boundService.setActive(controller, activePage)
        boundService.ensureLoaded()
    }
    function initialize() {
        if (initialized) return
        initialized = true
        startupPending = activePage && !!sharedState
        bindService()
        Qt.callLater(resumeFavorite)
    }
    onSharedStateChanged: {
        if (!initialized) return
        cancelResume()
        removalOptOut = ""
        bindService()
    }
    Component.onDestruction: if (boundService && typeof boundService.detach === "function") boundService.detach(controller)
    onActivePageChanged: {
        if (!activePage) cancelResume()
        if (initialized && sharedState) sharedState.setActive(controller, activePage)
    }
    function resumeFavorite() {
        if (!startupPending || !activePage || !canUpdate || !sharedState.loaded) return
        if (!channels.length) { cancelResume(); return }
        if (!sharedState.profilesReady()) return
        cancelResume()
        if (wantPlayback || inOverview) return
        const last = playbackPrefs.value(widgetId, selected)
        const channel = channels.includes(last) && profileLive(last)
            ? last : channels.find(name => profileLive(name))
        if (!channel) return
        playbackChannel = channel
        playRequested(true)
    }
    function canRemove(channel) {
        return canUpdate && channels.includes(channel)
    }
    function removeFavorite(channel, remember) {
        if (!canRemove(channel)) return
        removalOptOut = remember ? channel : ""
        updateState("remove", channel)
    }
    function updateState(action, value) {
        if (!canUpdate) return false
        // operationStarted cancels pending resumes only for accepted requests.
        return sharedState.updateState(controller, action, value)
    }
    function applyOperation(client, action, channel) {
        if (client !== controller) return
        if (action === "remove" && removalOptOut && !channels.includes(removalOptOut)) {
            removalOptOutConfirmed()
            removalOptOut = ""
        }
        stateApplied()
        // A successful explicit add/select keeps the existing play gesture,
        // but only for its originating widget. Load/removal never touch media.
        if (channel && (action === "select" || action === "add")) {
            playbackChannel = channel
            playRequested(false)
        }
    }
    readonly property Connections sharedEvents: Connections {
        target: controller.sharedState
        function onOperationStarted(action) { if (action !== "load") controller.cancelResume() }
        function onOperationApplied(client, action, channel) { controller.applyOperation(client, action, channel) }
        function onStateSettled() {
            controller.removalOptOut = ""
            if (!controller.sharedState.loaded) controller.cancelResume()
            Qt.callLater(controller.resumeFavorite)
        }
        function onProfilesSettled(valid) {
            if (!valid) controller.cancelResume()
            Qt.callLater(controller.resumeFavorite)
        }
    }
}

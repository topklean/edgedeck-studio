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

    readonly property var stateWorker: sharedState.stateWorker
    readonly property var channels: sharedState.channels
    readonly property var orderedChannels: sharedState.orderedChannels
    readonly property var profiles: sharedState.profiles
    readonly property bool profileStatusValid: sharedState.profileStatusValid
    readonly property string notice: sharedState.notice
    readonly property string selected: sharedState.selected
    property string playbackChannel: ""
    property bool startupPending: false
    property bool initialized: false
    property string removalOptOut: ""
    function profileName(channel) { return sharedState.profileName(channel) }
    function profileAvatar(channel) { return sharedState.profileAvatar(channel) }
    function profileOffline(channel) { return sharedState.profileOffline(channel) }
    function profileLive(channel) { return sharedState.profileLive(channel) }
    function refreshProfiles(periodic) { sharedState.refreshProfiles(periodic) }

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
    function initialize() {
        if (initialized) return
        initialized = true
        startupPending = activePage
        sharedState.setActive(controller, activePage)
        sharedState.ensureLoaded()
        Qt.callLater(resumeFavorite)
    }
    Component.onDestruction: if (initialized && sharedState && typeof sharedState.detach === "function") sharedState.detach(controller)
    onActivePageChanged: {
        if (!activePage) cancelResume()
        if (initialized) sharedState.setActive(controller, activePage)
    }
    function resumeFavorite() {
        if (!startupPending || !activePage || !sharedState.loaded || stateWorker.running ||
                sharedState.profileWorker.running) return
        if (!channels.length) { cancelResume(); return }
        if (!profileStatusValid || !sharedState.receivedProfiles || sharedState.lastProfileKey !== channels.join(",")) return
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
        return !stateWorker.running && channels.includes(channel)
    }
    function removeFavorite(channel, remember) {
        if (!canRemove(channel)) return
        removalOptOut = remember ? channel : ""
        updateState("remove", channel)
    }
    function updateState(action, value) {
        if (!sharedState || !stateWorker || stateWorker.running) return false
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

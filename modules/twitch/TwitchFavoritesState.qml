import QtQml

// One authoritative projection of the persistent favorites file per shell.
// Transport is injected so the real state machine can also run in Qt Quick Test.
QtObject {
    id: controller
    required property var stateWorker
    required property var profileWorker
    required property string script
    required property string profileScript
    property string accountId: ""
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (typeof i18n !== "undefined" && i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property var activeClients: []
    readonly property bool activePage: activeClients.length > 0
    property bool loaded: false
    property bool receivedState: false
    property string stateAction: ""
    property var requester: null
    property string notice: tr("twitch.favState.loading", null, "Chargement des favoris…")
    property string selected: ""
    signal operationStarted(string action)
    signal operationApplied(var client, string action, string channel)
    signal stateSettled()
    signal profilesSettled(bool valid)

    function setActive(client, active) {
        if (!client || activeClients.includes(client) === active) return
        const next = activeClients.filter(item => item !== client)
        if (active) next.push(client)
        activeClients = next
    }
    function detach(client) {
        setActive(client, false)
        if (requester === client) requester = null
    }
    readonly property bool stateAvailable: !!stateWorker
    function canUpdate() {
        return !!stateWorker && !stateWorker.running
    }
    function profilesReady() {
        return !!profileWorker && !profileWorker.running && receivedProfiles && profileStatusValid
            && profileRequestRevision === channelsRevision && lastProfileKey === channels.join(",")
    }
    function ensureLoaded() {
        if (!loaded && canUpdate()) updateState(null, "load", "")
    }
    onActivePageChanged: {
        if (activePage) {
            if (Date.now() - lastProfileAttempt >= 60000) profileStatusValid = false
            ensureLoaded()
            refreshProfiles()
        }
    }
    function updateState(client, action, value) {
        if (!canUpdate()) return false
        if (action === "select" && !channels.includes(value)) return false
        receivedState = false
        requester = client
        stateAction = action
        const prefix = (typeof accountId === "string" && accountId) ? ["--account", accountId] : []
        stateWorker.command = ["python3", "-u", script].concat(prefix, [action], action === "load" ? [] : [value])
        if (action === "import") notice = tr("twitch.favState.importing", null, "Import en cours…")
        operationStarted(action)
        stateWorker.running = true
        return true
    }
    function acceptState(line) {
        try {
            const data = JSON.parse(line)
            if (!data.ok) { receivedState = true; notice = (stateAction === "import" ? tr("twitch.favState.importPrefix", null, "Import : ") : "") + data.message; return }
            if (stateAction === "select" && data.selected !== stateWorker.command[stateWorker.command.length - 1])
                throw new Error("Unexpected selection")
            if (data.ok !== true || (data.groups !== undefined && !Array.isArray(data.groups)) ||
                    (data.favorites !== undefined && !Array.isArray(data.favorites)) ||
                    !Array.isArray(data.channels) || !data.channels.every(channel => typeof channel === "string") ||
                    typeof data.selected !== "string" || (data.selected && !data.channels.includes(data.selected)))
                throw new Error("Invalid favorites projection")
            // Legacy fixtures and older workers may omit the detailed projection.
            const nextGroups = Array.isArray(data.groups) ? data.groups : [{id:"ungrouped", name:"Non classés"}]
            const nextRows = Array.isArray(data.favorites) ? data.favorites : data.channels.map(c => ({login:c, groupId:"ungrouped"}))
            if (!nextGroups.some(g => g.id === "ungrouped") || nextRows.length !== data.channels.length ||
                    nextRows.some((r,i) => r.login !== data.channels[i] || !nextGroups.some(g => g.id === r.groupId)))
                throw new Error("Invalid favorites groups")
            receivedState = true
            groups = nextGroups
            favoriteRows = nextRows
            if (data.channels.length !== channels.length || data.channels.some((channel, index) => channel !== channels[index])) {
                channelsRevision++
                profileStatusValid = false
                channels = data.channels
            }
            selected = data.selected
            loaded = true
            notice = stateAction === "import"
                ? tr("twitch.favState.importDone", { count: channels.length }, "Import terminé · " + channels.length + " favori(s)")
                : tr("twitch.favorites.count", { count: channels.length }, channels.length + " favori(s)")
            operationApplied(requester, stateAction, selected)
        } catch (e) { notice = (stateAction === "import" ? tr("twitch.favState.importPrefix", null, "Import : ") : "") + tr("twitch.favState.invalidResponse", null, "Réponse favoris invalide.") }
    }
    function stateExited(code) {
        requester = null
        if (!receivedState) notice = (stateAction === "import" ? tr("twitch.favState.importPrefix", null, "Import : ") : "") + tr("twitch.favState.serviceUnavailable", null, "Service favoris indisponible.")
        stateSettled()
    }
    property var groups: [{id:"ungrouped", name:"Non classés"}]
    property var favoriteRows: []
    property var channels: []
    // Presentation only; never reorder the stored favorites or select by index.
    property var orderedChannels: []
    property var profiles: ({})
    property bool profileStatusValid: false
    property bool receivedProfiles: false
    property int channelsRevision: 0
    property int profileRequestRevision: -1
    property string lastProfileKey: ""
    property double lastProfileAttempt: 0
    function profileName(channel) {
        const info = Object.prototype.hasOwnProperty.call(profiles, channel) ? profiles[channel] : null
        return info && info.name ? info.name : channel
    }
    function profileAvatar(channel) {
        const info = Object.prototype.hasOwnProperty.call(profiles, channel) ? profiles[channel] : null
        return info && info.avatar ? info.avatar : ""
    }
    function profileOffline(channel) {
        const info = Object.prototype.hasOwnProperty.call(profiles, channel) ? profiles[channel] : null
        return profileStatusValid && !!info && info.live === false
    }
    function updateFavoriteOrder() {
        const live = [], unknown = [], offline = []
        for (const channel of channels) {
            const info = Object.prototype.hasOwnProperty.call(profiles, channel) ? profiles[channel] : null
            if (profileOffline(channel)) offline.push(channel)
            else if (profileStatusValid && info && info.live === true) live.push(channel)
            else unknown.push(channel)
        }
        const next = live.concat(unknown, offline)
        // Avoid resetting the ListView on avatar-only or unchanged status updates.
        if (next.length !== orderedChannels.length || next.some((channel, index) => channel !== orderedChannels[index]))
            orderedChannels = next
    }
    readonly property Connections ordering: Connections {
        target: controller
        function onChannelsChanged() { Qt.callLater(controller.updateFavoriteOrder) }
        function onProfilesChanged() { Qt.callLater(controller.updateFavoriteOrder) }
        function onProfileStatusValidChanged() { Qt.callLater(controller.updateFavoriteOrder) }
    }
    function logProfileStatus(data) {
        let live = 0, offline = 0, unknown = 0
        for (const channel of controller.channels) {
            const info = Object.prototype.hasOwnProperty.call(data.profiles, channel) ? data.profiles[channel] : null
            if (info && info.live === true) live++
            else if (info && info.live === false) offline++
            else unknown++
        }
        // Only aggregate counts and a sanitized error from the local worker.
        console.log("[EdgeDeck favorites] live=" + live + " offline=" + offline + " unknown=" + unknown
                    + (data.status_error ? " status_error=" + data.status_error : ""))
    }
    function refreshProfiles(periodic) {
        if (!activePage || !channels.length || !profileWorker || profileWorker.running) return
        const key = channels.join(",")
        const now = Date.now()
        if (!periodic && profileRequestRevision === channelsRevision && key === lastProfileKey && now - lastProfileAttempt < 60000) return
        if (profileRequestRevision !== channelsRevision || key !== lastProfileKey) profileStatusValid = false
        profileRequestRevision = channelsRevision
        lastProfileKey = key; lastProfileAttempt = now
        receivedProfiles = false
        const prefix = (typeof accountId === "string" && accountId) ? ["--account", accountId] : []
        profileWorker.command = ["python3", "-u", profileScript].concat(prefix, channels)
        profileWorker.running = true
    }
    onChannelsChanged: Qt.callLater(refreshProfiles)
    function profileLive(channel) {
        const info = Object.prototype.hasOwnProperty.call(profiles, channel) ? profiles[channel] : null
        return profileStatusValid && !!info && info.live === true
    }

    function acceptProfiles(line) {
        if (profileRequestRevision !== channelsRevision || lastProfileKey !== channels.join(",")) return
        try {
            const data = JSON.parse(line)
            if (data.ok === true && data.profiles) {
                const next = data.profiles
                const requested = new Set(channels)
                if (typeof next !== "object" || Array.isArray(next) || Object.keys(next).some(login => {
                    const info = next[login]
                    return !requested.has(login) || !info || typeof info !== "object" || Array.isArray(info)
                        || (info.live !== undefined && typeof info.live !== "boolean")
                })) throw new Error("Invalid profiles")
                profiles = data.profiles
                receivedProfiles = true
                profileStatusValid = true
                logProfileStatus(data)
            } else {
                profileStatusValid = false
                console.warn("[EdgeDeck favorites] " + (data.message || "Profils indisponibles"))
            }
        } catch (e) {
            profileStatusValid = false
            console.warn("[EdgeDeck favorites] Réponse JSON invalide")
        }
    }
    function profilesExited(code) {
        const current = profileRequestRevision === channelsRevision && lastProfileKey === channels.join(",")
        if (current && (code !== 0 || !receivedProfiles)) profileStatusValid = false
        if (!receivedProfiles) console.warn("[EdgeDeck favorites] Worker sans profils valides, code=" + code)
        if (current) profilesSettled(code === 0 && receivedProfiles && profileStatusValid)
        Qt.callLater(refreshProfiles)
    }
    readonly property Timer profileTimer: Timer {
        interval: 60000; repeat: true; running: controller.activePage
        onTriggered: controller.refreshProfiles(true)
    }
}

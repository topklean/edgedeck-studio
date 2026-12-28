import QtQuick
import QtMultimedia
import "AudioRouting.js" as Routing

// One shared Qt catalogue; DashboardStore owns persistent requests by stable widget ID.
QtObject {
    id: routing
    property var widgetModel: null
    property int widgetRevision: 0
    property var extraStores: []
    property int extraRevision: 0
    property var i18n: null
    required property var routeStore
    readonly property string _requestsJson: {
        routing.widgetRevision
        routing.extraRevision
        const merged = Routing.requestsFromModel(routing.widgetModel)
        const extras = Array.isArray(routing.extraStores) ? routing.extraStores : []
        for (let i = 0; i < extras.length; ++i) {
            const s = extras[i]
            if (!s || !s.widgets) continue
            const part = Routing.requestsFromModel(s.widgets)
            const keys = Object.keys(part)
            for (let k = 0; k < keys.length; ++k) merged[keys[k]] = part[keys[k]]
        }
        return JSON.stringify(merged)
    }
    readonly property var requests: JSON.parse(_requestsJson)
    readonly property QtObject devices: MediaDevices { id: mediaDevices }
    readonly property var instances: {
        routing.widgetRevision
        routing.extraRevision
        const list = Routing.playerInstances(routing.widgetModel)
        const extras = Array.isArray(routing.extraStores) ? routing.extraStores : []
        for (let i = 0; i < extras.length; ++i) {
            const s = extras[i]
            if (!s || !s.widgets) continue
            const part = Routing.playerInstances(s.widgets)
            for (let j = 0; j < part.length; ++j) list.push(part[j])
        }
        return list
    }

    // Live handles only; registration does not change the stored route or create a node.
    property var liveHandles: []
    function registerOutput(wid, output, writeVolume) {
        liveHandles=Routing.registerHandle(liveHandles,wid,output,writeVolume)
    }
    function unregisterOutput(output) {
        liveHandles=Routing.unregisterHandle(liveHandles,output)
    }
    function controlFor(wid) {
        return Routing.playerHandle(instances,liveHandles,wid)
    }
    function setPlayerVolume(wid, level) {
        return Routing.writePlayerVolume(controlFor(wid),level)
    }
    function setPlayerMuted(wid, muted) {
        return Routing.writePlayerMute(controlFor(wid),muted)
    }
    function routeFor(wid) {
        return Routing.resolve(mediaDevices.audioOutputs, mediaDevices.defaultAudioOutput,
            Routing.requestFor(routing.requests, wid))
    }
    function setRoute(target, id) {
        const match = Routing.resolveTarget(instances, target)
        if (!match.ok) return JSON.stringify(match)
        // Reject unknown IDs without touching the old route. Empty means system default.
        if (typeof id !== "string" || (id !== "" && !Routing.findOutput(mediaDevices.audioOutputs, id)))
            return JSON.stringify({ok: false, error: "unknown-output"})
        let owner = null
        if (routeStore && (typeof routeStore.widget !== "function" || routeStore.widget(match.wid)))
            owner = routeStore
        if (!owner && typeof extraStores !== "undefined" && Array.isArray(extraStores)) {
            for (let i = 0; i < extraStores.length; ++i) {
                const s = extraStores[i]
                if (s && typeof s.widget === "function" && s.widget(match.wid)) { owner = s; break }
            }
        }
        if (!owner || !owner.setAudioRoute(match.wid, id))
            return JSON.stringify({ok: false, error: "store-unavailable"})
        return JSON.stringify({ok: true, wid: match.wid, role: match.role, requestedId: id})
    }
    function outputChoices(wid, t) {
        return Routing.outputChoices(mediaDevices.audioOutputs, Routing.requestFor(routing.requests, wid), t || routing.i18n)
    }
    function snapshot() {
        const players = instances.map(p => Object.assign({}, p, Routing.describe(routeFor(p.wid))))
        // Legacy convenience fields are only meaningful for an unambiguous role.
        function legacy(role) {
            const match = Routing.resolveTarget(instances, role)
            return match.ok ? Routing.describe(routeFor(match.wid)) : {state: match.error}
        }
        return JSON.stringify({outputs: Routing.describeOutputs(mediaDevices.audioOutputs),
            players: players, twitch: legacy("twitch"), video: legacy("video")})
    }
}

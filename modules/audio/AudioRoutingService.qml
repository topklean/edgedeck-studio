import QtQuick
import QtMultimedia
import "AudioRouting.js" as Routing

// One shared Qt catalogue; DashboardStore owns persistent requests by stable widget ID.
QtObject {
    id: routing
    property var widgetModel: null
    property int widgetRevision: 0
    required property var routeStore
    readonly property var requests: {
        routing.widgetRevision
        return Routing.requestsFromModel(routing.widgetModel)
    }
    readonly property QtObject devices: MediaDevices { id: mediaDevices }
    readonly property var instances: {
        routing.widgetRevision
        return Routing.playerInstances(routing.widgetModel)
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
        if (!routeStore || !routeStore.setAudioRoute(match.wid, id))
            return JSON.stringify({ok: false, error: "store-unavailable"})
        return JSON.stringify({ok: true, wid: match.wid, role: match.role, requestedId: id})
    }
    function outputChoices(wid) {
        return Routing.outputChoices(mediaDevices.audioOutputs, Routing.requestFor(routing.requests, wid))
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

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../core/Audio.js" as AudioLogic

// One non-visual owner per shell, shared by all pages, Studio and the drawer.
// Track candidates before filtering: stream metadata is available once bound.
Scope {
    id: audioService
    property var coreDaemon: null
    property alias peakBroker: peaks
    AudioPeakBroker { id: peaks }
    function _syncPipewireBase() {
        if (!coreDaemon || !coreDaemon.httpBase) return
        if (typeof Pipewire.apiBase === "string") {
            if (Pipewire.apiBase !== coreDaemon.httpBase) Pipewire.apiBase = coreDaemon.httpBase
            if (typeof Pipewire.refresh === "function") Pipewire.refresh()
        }
    }
    Connections {
        target: audioService.coreDaemon
        ignoreUnknownSignals: true
        function onDaemonReady() { audioService._syncPipewireBase() }
        function onHttpBaseChanged() { audioService._syncPipewireBase() }
    }
    readonly property var trackedAudioNodes: {
        let a=[];for(let n of Pipewire.nodes.values)if(n && n.audio!==null && n.audio!==undefined)a.push(n)
        return a
    }
    readonly property var audioCandidates: AudioLogic.mixerNodes(trackedAudioNodes)
    property var audioNodes: []
    // Do not recreate mixer delegates when only a measurement stream appears/disappears.
    function syncAudioNodes() {
        if (audioCandidates && !AudioLogic.sameNodes(audioNodes, audioCandidates)) audioNodes = audioCandidates
    }
    onAudioCandidatesChanged: syncAudioNodes()
    function audioKey(node) { return AudioLogic.key(node) }
    PwObjectTracker { objects: audioService.trackedAudioNodes }
    Component.onCompleted: syncAudioNodes()
}

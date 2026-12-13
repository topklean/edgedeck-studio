import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../core/Audio.js" as AudioLogic

// One non-visual owner per shell, shared by all pages, Studio and the drawer.
// Track candidates before filtering: stream metadata is available once bound.
Scope {
    id: audioService
    property alias peakBroker: peaks
    AudioPeakBroker { id: peaks }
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

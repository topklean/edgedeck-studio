pragma Singleton
import QtQml

QtObject {
    id: pwRoot
    property var nodes: ({ values: [] })
    property var defaultAudioSink: null
    property var defaultAudioSource: null
    property string apiBase: "http://127.0.0.1:47620"
    property var _nodePool: ({})
    property bool _fetching: false
    property string _lastJson: ""

    readonly property Component _nodeComp: Component {
        QtObject {
            id: pwNode
            property int id: 0
            property string kind: "sink"
            property string name: ""
            property string description: ""
            property string nickname: ""
            property bool isSink: false
            property bool isStream: false
            property bool ready: true
            property var properties: ({})
            property var _owner: null

            readonly property QtObject audio: QtObject {
                id: pwAudio
                property real volume: 1.0
                property bool muted: false
                property var channels: [PwAudioChannel.FrontLeft, PwAudioChannel.FrontRight]
                property bool _syncing: false
                property double _lastSendMs: 0
                property bool _pendingSend: false

                readonly property Timer _volThrottle: Timer {
                    interval: 25
                    repeat: false
                    onTriggered: {
                        if (pwAudio._pendingSend && pwNode._owner) {
                            pwAudio._pendingSend = false
                            pwAudio._lastSendMs = Date.now()
                            pwNode._owner._postVolume(pwNode.kind, pwNode.id, pwAudio.volume)
                        }
                    }
                }

                onVolumeChanged: {
                    if (_syncing || !pwNode._owner) return
                    const now = Date.now()
                    if (now - _lastSendMs >= 25 && !_volThrottle.running) {
                        _lastSendMs = now
                        _pendingSend = false
                        pwNode._owner._postVolume(pwNode.kind, pwNode.id, pwAudio.volume)
                        _volThrottle.start()
                    } else {
                        _pendingSend = true
                        if (!_volThrottle.running) _volThrottle.start()
                    }
                }
                onMutedChanged: {
                    if (!_syncing && pwNode._owner) pwNode._owner._postMute(pwNode.kind, pwNode.id, muted)
                }
            }
        }
    }

    function _postJson(path, payload) {
        const xhr = new XMLHttpRequest()
        xhr.open("POST", apiBase + path)
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.send(JSON.stringify(payload))
    }

    function _postVolume(kind, id, volume) {
        const v = Math.max(0.0, Math.min(1.5, Number(volume) || 0.0))
        _postJson("/api/audio/volume", { kind: kind, id: id, volume: v })
    }

    function _postMute(kind, id, muted) {
        _postJson("/api/audio/mute", { kind: kind, id: id, muted: !!muted })
    }

    function refresh() {
        if (_fetching) return
        _fetching = true
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            pwRoot._fetching = false
            if (xhr.status !== 200) return
            if (xhr.responseText === pwRoot._lastJson) return
            pwRoot._lastJson = xhr.responseText
            try {
                const data = JSON.parse(xhr.responseText)
                if (!data || !data.ok || !Array.isArray(data.nodes)) return
                pwRoot._applySnapshot(data)
            } catch (e) {}
        }
        xhr.open("GET", apiBase + "/api/audio")
        xhr.send()
    }

    function _applySnapshot(data) {
        const nextPool = {}
        const list = []
        let defSink = null
        let defSource = null
        const defSinkName = typeof data.defaultSinkName === "string" ? data.defaultSinkName : (typeof data.defaultSink === "string" ? data.defaultSink : "")
        const defSourceName = typeof data.defaultSourceName === "string" ? data.defaultSourceName : (typeof data.defaultSource === "string" ? data.defaultSource : "")

        for (let i = 0; i < data.nodes.length; i++) {
            const raw = data.nodes[i]
            if (!raw || typeof raw !== "object") continue
            const k = (raw.kind || "sink") + ":" + String(raw.id)
            let obj = _nodePool[k]
            if (!obj) {
                obj = _nodeComp.createObject(pwRoot, {
                    _owner: pwRoot,
                    id: Number(raw.id) || 0,
                    kind: String(raw.kind || "sink")
                })
            }
            obj.name = String(raw.name || "")
            obj.description = String(raw.description || raw.name || "")
            obj.nickname = String(raw.nickname || raw.description || raw.name || "")
            obj.isSink = !!raw.isSink
            obj.isStream = !!raw.isStream
            obj.ready = raw.ready !== false
            obj.properties = (raw.properties && typeof raw.properties === "object") ? raw.properties : ({})

            if (obj.audio && !obj.audio._volThrottle.running && (Date.now() - obj.audio._lastSendMs) > 350) {
                obj.audio._syncing = true
                const nextVol = typeof raw.volume === "number" && isFinite(raw.volume) ? raw.volume : 1.0
                if (Math.abs(obj.audio.volume - nextVol) > 0.004) obj.audio.volume = nextVol
                const nextMuted = !!raw.muted
                if (obj.audio.muted !== nextMuted) obj.audio.muted = nextMuted
                obj.audio._syncing = false
            }

            nextPool[k] = obj
            list.push(obj)
            if (!obj.isStream && obj.isSink && defSinkName && obj.name === defSinkName) defSink = obj
            if (!obj.isStream && !obj.isSink && defSourceName && obj.name === defSourceName) defSource = obj
        }

        for (const oldKey in _nodePool) {
            if (!nextPool[oldKey] && _nodePool[oldKey]) {
                _nodePool[oldKey].destroy()
            }
        }
        _nodePool = nextPool
        defaultAudioSink = defSink
        defaultAudioSource = defSource

        const prevVals = nodes && Array.isArray(nodes.values) ? nodes.values : []
        let changed = prevVals.length !== list.length
        if (!changed) {
            for (let j = 0; j < list.length; j++) {
                if (prevVals[j] !== list[j]) { changed = true; break }
            }
        }
        if (changed) {
            nodes = { values: list }
        }
    }

    readonly property Timer _pollTimer: Timer {
        interval: 2500
        repeat: true
        running: true
        onTriggered: pwRoot.refresh()
    }

    Component.onCompleted: Qt.callLater(refresh)
}

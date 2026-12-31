pragma Singleton
import QtQml

QtObject {
    id: mprisRoot
    property var players: ({ values: [] })
    property string apiBase: "http://127.0.0.1:47620"
    property var _pool: ({})
    property bool _fetching: false
    property string _lastJson: ""

    readonly property Component _playerComp: Component {
        QtObject {
            id: pObj
            property string dbusName: ""
            property string identity: ""
            property string desktopEntry: ""
            property bool isPlaying: false
            property int playbackState: MprisPlaybackState.Stopped
            property string trackTitle: ""
            property string trackArtist: ""
            property string trackAlbum: ""
            property string trackArtUrl: ""
            property bool canControl: true
            property bool canPlay: true
            property bool canPause: true
            property bool canGoNext: true
            property bool canGoPrevious: true
            property bool canTogglePlaying: true
            property var _owner: null

            function togglePlaying() { if (_owner) _owner._sendAction(dbusName, "toggle") }
            function play() { if (_owner) _owner._sendAction(dbusName, "play") }
            function pause() { if (_owner) _owner._sendAction(dbusName, "pause") }
            function next() { if (_owner) _owner._sendAction(dbusName, "next") }
            function previous() { if (_owner) _owner._sendAction(dbusName, "previous") }
            function stop() { if (_owner) _owner._sendAction(dbusName, "stop") }
        }
    }

    function _sendAction(playerName, action) {
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) Qt.callLater(mprisRoot.refresh)
        }
        xhr.open("POST", apiBase + "/api/media/action")
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.send(JSON.stringify({ player: playerName, action: action }))
    }

    function refresh() {
        if (_fetching) return
        _fetching = true
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            mprisRoot._fetching = false
            if (xhr.status !== 200) return
            if (xhr.responseText === mprisRoot._lastJson) return
            mprisRoot._lastJson = xhr.responseText
            try {
                const data = JSON.parse(xhr.responseText)
                if (!data || !data.ok || !Array.isArray(data.players)) return
                mprisRoot._applySnapshot(data.players)
            } catch (e) {}
        }
        xhr.open("GET", apiBase + "/api/media")
        xhr.send()
    }

    function _applySnapshot(arr) {
        const nextPool = {}
        const list = []
        for (let i = 0; i < arr.length; i++) {
            const raw = arr[i]
            if (!raw || typeof raw !== "object" || !raw.dbusName) continue
            const key = String(raw.dbusName)
            let obj = _pool[key]
            if (!obj) {
                obj = _playerComp.createObject(mprisRoot, { _owner: mprisRoot, dbusName: key })
            }
            obj.identity = String(raw.identity || key)
            obj.desktopEntry = String(raw.desktopEntry || "")
            obj.isPlaying = !!raw.isPlaying
            const st = String(raw.status || "Stopped").toLowerCase()
            obj.playbackState = st === "playing"
                ? MprisPlaybackState.Playing
                : (st === "paused" ? MprisPlaybackState.Paused : MprisPlaybackState.Stopped)
            obj.trackTitle = String(raw.trackTitle || "")
            obj.trackArtist = String(raw.trackArtist || "")
            obj.trackAlbum = String(raw.trackAlbum || "")
            obj.trackArtUrl = String(raw.trackArtUrl || "")
            obj.canControl = raw.canControl !== false
            obj.canPlay = raw.canPlay !== false
            obj.canPause = raw.canPause !== false
            obj.canGoNext = raw.canGoNext !== false
            obj.canGoPrevious = raw.canGoPrevious !== false
            obj.canTogglePlaying = raw.canTogglePlaying !== false

            nextPool[key] = obj
            list.push(obj)
        }

        for (const oldKey in _pool) {
            if (!nextPool[oldKey] && _pool[oldKey]) {
                _pool[oldKey].destroy()
            }
        }
        _pool = nextPool

        const prevVals = players && Array.isArray(players.values) ? players.values : []
        let changed = prevVals.length !== list.length
        if (!changed) {
            for (let j = 0; j < list.length; j++) {
                if (prevVals[j] !== list[j]) { changed = true; break }
            }
        }
        if (changed) {
            players = { values: list }
        }
    }

    readonly property Timer _pollTimer: Timer {
        interval: 2500
        repeat: true
        running: true
        onTriggered: mprisRoot.refresh()
    }

    Component.onCompleted: Qt.callLater(refresh)
}

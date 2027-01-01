import QtQuick
import Quickshell
import Quickshell.Io

// Persistent JSON-lines RPC client for backend/music_worker.py.
// Replaces repetitive short-lived Process spawns with one warm Python/SQLite worker,
// request/response correlation by id, and optional tag-based last-write-wins filtering.
Item {
    id: client
    visible: false

    property bool autoStart: false
    property var coreDaemon: null
    readonly property bool useCoreMusic: !!(coreDaemon && coreDaemon.ready && Quickshell.env("EDGE_LEGACY_MUSIC") !== "1")
    readonly property bool useNativeSql: !!(typeof Quickshell.nativeMusicAvailable === "boolean" && Quickshell.nativeMusicAvailable && Quickshell.env("EDGE_LEGACY_MUSIC") !== "1")
    property int idleShutdownMs: 15000
    readonly property string workerScript: Quickshell.shellDir + "/backend/music_worker.py"
    readonly property bool ready: useNativeSql || useCoreMusic || (_workerReady && workerProc.running)
    readonly property int inFlightCount: _inFlightCount

    property bool _workerReady: false
    property int _nextId: 1
    property int _inFlightCount: 0
    property double _lastWorkerActivityMs: 0
    property var _pending: ({})       // reqId -> { cb, tag }
    property var _nativePending: ({}) // reqId -> { cb, tag }
    property var _latestByTag: ({})  // tag -> reqId
    property var _outboundQueue: []  // serialized JSON lines waiting for worker ready
    property bool _shuttingDown: false

    onAutoStartChanged: {
        if (autoStart) ensureRunning()
    }

    Component.onCompleted: {
        if (autoStart) ensureRunning()
    }

    Component.onDestruction: {
        shutdown()
    }

    function ensureRunning() {
        if (_shuttingDown) return
        if (!workerProc.running) {
            _workerReady = false
            workerProc.command = ["python3", "-u", workerScript]
            workerProc.running = true
        }
    }

    function shutdown() {
        _shuttingDown = true
        _outboundQueue = []
        _pending = ({})
        _latestByTag = ({})
        _inFlightCount = 0
        if (workerProc.running) {
            try {
                workerProc.write(JSON.stringify({ id: 0, cmd: "shutdown" }) + "\n")
            } catch (e) {}
            workerProc.running = false
        }
    }

    function call(cmd, args, payload, callback) {
        return _enqueue("", cmd, args, payload, callback)
    }

    // Last-write-wins variant: if a newer request is sent with the same tag,
    // stale responses for previous requests with that tag are silently discarded.
    function callLatest(tag, cmd, args, payload, callback) {
        return _enqueue(String(tag || ""), cmd, args, payload, callback)
    }

    function _enqueue(tag, cmd, args, payload, callback) {
        if (_shuttingDown) return -1
        const c = String(cmd || "")
        const argList = Array.isArray(args) ? args.map(a => String(a)) : []
        const cb = typeof callback === "function" ? callback : null

        // Route hot-path playback commands directly to Tenor SIMD core (zero Python!)
        if (useCoreMusic && coreDaemon && typeof coreDaemon.rpcCall === "function") {
            if (c === "waveform" && argList.length > 0) {
                const reqId = _nextId++
                if (tag.length > 0) _latestByTag[tag] = reqId
                const p = argList[0]
                const bins = argList.length > 1 ? (parseInt(argList[1], 10) || 120) : 120
                coreDaemon.rpcCall("music.dsp.analyze", { path: p, bins: bins }, function(resp) {
                    if (tag.length > 0 && _latestByTag[tag] !== reqId) return
                    if (!cb) return
                    if (resp && resp.ok && resp.result && resp.result.ok) cb(resp.result)
                    else cb({ ok: false, error: (resp && resp.error) || "dsp_failed" })
                })
                return reqId
            }
            if (c === "analyze-loudness" && argList.length > 0) {
                const reqId = _nextId++
                if (tag.length > 0) _latestByTag[tag] = reqId
                const p = argList[0]
                coreDaemon.rpcCall("music.dsp.analyze", { path: p, bins: 64 }, function(resp) {
                    if (tag.length > 0 && _latestByTag[tag] !== reqId) return
                    if (!cb) return
                    if (resp && resp.ok && resp.result && resp.result.ok) cb(resp.result)
                    else cb({ ok: false, error: (resp && resp.error) || "dsp_failed" })
                })
                return reqId
            }
            if (c === "save-state" && payload && typeof payload === "object") {
                const reqId = _nextId++
                if (tag.length > 0) _latestByTag[tag] = reqId
                coreDaemon.rpcCall("music.state.save", { state: payload }, function(resp) {
                    if (tag.length > 0 && _latestByTag[tag] !== reqId) return
                    if (!cb) return
                    cb((resp && resp.ok && resp.result) ? resp.result : { ok: false, error: "save_state_failed" })
                })
                return reqId
            }
        }

        // Route SQLite library queries directly to native C++ libsqlite3 engine (zero Python!)
        if (useNativeSql && typeof Quickshell.musicCanHandle === "function" && Quickshell.musicCanHandle(c)) {
            const reqId = _nextId++
            _nativePending[reqId] = { cb: cb, tag: tag }
            if (tag.length > 0) _latestByTag[tag] = reqId
            Quickshell.musicDispatch(reqId, c, argList, payload !== undefined ? payload : null)
            return reqId
        }

        if (useCoreMusic && c === "record-play" && !workerProc.running) {
            if (cb) cb({ ok: true, deferred: true })
            return _nextId++
        }

        _lastWorkerActivityMs = Date.now()
        if (!workerProc.running) {
            console.log("[EdgeDeck Music] start on-demand music_worker.py cmd=" + c + " useCore=" + useCoreMusic)
        }
        ensureRunning()
        const reqId = _nextId++
        const msg = {
            id: reqId,
            cmd: c,
            args: argList
        }
        if (payload !== undefined && payload !== null) {
            msg.payload = payload
        }
        _pending[reqId] = { cb: cb, tag: tag }
        if (tag.length > 0) _latestByTag[tag] = reqId
        _inFlightCount = Object.keys(_pending).length

        const line = JSON.stringify(msg) + "\n"
        if (_workerReady && workerProc.running) {
            try {
                workerProc.write(line)
            } catch (e) {
                _outboundQueue.push(line)
            }
        } else {
            _outboundQueue.push(line)
        }
        return reqId
    }

    function _flushOutbound() {
        if (!_workerReady || !workerProc.running || _outboundQueue.length === 0) return
        const q = _outboundQueue
        _outboundQueue = []
        for (let i = 0; i < q.length; i++) {
            try {
                workerProc.write(q[i])
            } catch (e) {
                _outboundQueue.push(q[i])
            }
        }
    }

    function _failAllPending(reason) {
        const copy = _pending
        _pending = ({})
        _inFlightCount = 0
        for (const k in copy) {
            const entry = copy[k]
            if (entry && entry.cb) {
                try {
                    entry.cb({ ok: false, error: reason || "worker-exited" })
                } catch (e) {}
            }
        }
    }

    function _handleLine(raw) {
        const line = String(raw || "").trim()
        if (!line.startsWith("{")) return
        let msg = null
        try {
            msg = JSON.parse(line)
        } catch (e) {
            return
        }
        if (!msg || typeof msg !== "object") return
        if (msg.event === "ready") {
            _workerReady = true
            _flushOutbound()
            return
        }
        const reqId = msg.id
        if (reqId === undefined || reqId === null) return
        const entry = _pending[reqId]
        if (!entry) return
        delete _pending[reqId]
        _inFlightCount = Object.keys(_pending).length
        _lastWorkerActivityMs = Date.now()

        if (entry.tag && _latestByTag[entry.tag] !== reqId) {
            return
        }
        if (entry.cb) {
            const res = (msg.result && typeof msg.result === "object")
                ? msg.result
                : { ok: !!msg.ok, error: msg.error || "invalid-response" }
            entry.cb(res)
        }
    }

    Connections {
        target: Quickshell
        enabled: client.useNativeSql
        ignoreUnknownSignals: true
        function onMusicResponse(reqId, resultJson) {
            const entry = client._nativePending[reqId]
            if (!entry) return
            delete client._nativePending[reqId]
            if (entry.tag && client._latestByTag[entry.tag] !== reqId) return
            if (entry.cb) {
                let parsed = null
                try { parsed = JSON.parse(String(resultJson || "{}")) } catch (_) {}
                entry.cb(parsed || { ok: false, error: "invalid-native-json" })
            }
        }
    }

    Process {
        id: workerProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => client._handleLine(line)
        }
        onExited: (code) => {
            client._workerReady = false
            if (!client._shuttingDown) {
                client._failAllPending("worker-exited")
                if (client.autoStart) restartTimer.restart()
            }
        }
    }

    Timer {
        id: restartTimer
        interval: 600
        repeat: false
        onTriggered: {
            if (!client._shuttingDown && client.autoStart) client.ensureRunning()
        }
    }

    // Auto-shutdown on-demand Python SQLite worker after idle period to reclaim ~92 MB RAM
    Timer {
        id: idleShutdownTimer
        interval: 5000
        repeat: true
        running: !client._shuttingDown && workerProc.running
        onTriggered: {
            if (client._shuttingDown || !client.useCoreMusic || !workerProc.running) return
            const idleMs = Date.now() - client._lastWorkerActivityMs
            if (idleMs < client.idleShutdownMs) return
            if (client._inFlightCount > 0 || client._outboundQueue.length > 0) {
                if (idleMs < 45000) return
                console.log("[EdgeDeck Music] force idle shutdown music_worker.py (pending=" + client._inFlightCount + ")")
            } else {
                console.log("[EdgeDeck Music] idle shutdown music_worker.py (libération RAM)")
            }
            client._workerReady = false
            client._failAllPending("idle-shutdown")
            try { workerProc.write(JSON.stringify({ id: 0, cmd: "shutdown" }) + "\n") } catch (e) {}
            workerProc.running = false
        }
    }
}

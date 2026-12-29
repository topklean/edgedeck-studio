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
    readonly property string workerScript: Quickshell.shellDir + "/backend/music_worker.py"
    readonly property bool ready: _workerReady && workerProc.running
    readonly property int inFlightCount: _inFlightCount

    property bool _workerReady: false
    property int _nextId: 1
    property int _inFlightCount: 0
    property var _pending: ({})      // reqId -> { cb, tag }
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
        ensureRunning()
        const reqId = _nextId++
        const msg = {
            id: reqId,
            cmd: String(cmd || ""),
            args: Array.isArray(args) ? args.map(a => String(a)) : []
        }
        if (payload !== undefined && payload !== null) {
            msg.payload = payload
        }
        _pending[reqId] = { cb: typeof callback === "function" ? callback : null, tag: tag }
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
}

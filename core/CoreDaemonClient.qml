import QtQuick
import Quickshell
import Quickshell.Io

// Core singleton M05 bridge to the unified native Tenor daemon (`core/bin/edgedeck-core`).
// Uses the zero-dependency `--stdio-bridge` JSON-lines channel while edgedeck-core also serves
// HTTP/WebSocket (`ws://127.0.0.1:47620/ws`) for external clients & future PWA/C++ hosts.
Item {
    id: client
    visible: false

    readonly property bool lab: !!Quickshell.env("EDGE_LAB")
    readonly property string binaryPath: Quickshell.shellDir + "/core/bin/edgedeck-core"
    readonly property string pluginsDir: Quickshell.shellDir + "/core/edgedeck-core/plugins"
    readonly property string cacheDir: Quickshell.shellDir + "/.cache/edgedeck-core-plugins"
    property int listenPort: 47620
    property int boundPort: 47620
    property string httpBase: "http://127.0.0.1:47620"

    property bool ready: false
    property bool running: daemonProc.running
    property string wsUrl: ""
    property int pluginsLoaded: 0
    property var obsState: ({
        connected: false,
        currentScene: "",
        streaming: false,
        recording: false,
        scenes: []
    })
    property string lastError: ""

    property int _nextId: 1
    property var _pending: ({})
    property var _queue: []

    signal coreEvent(string eventName, var data)
    signal obsStateUpdated(var state)
    signal daemonReady(string url)

    function start() {
        if (lab || daemonProc.running) return
        lastError = ""
        daemonProc.running = true
    }

    function stop() {
        ready = false
        if (daemonProc.running) daemonProc.running = false
    }

    function rpcCall(method, params, callback) {
        if (lab || !method) return 0
        const id = _nextId
        _nextId = id + 1
        const req = { id: id, method: String(method), params: (params && typeof params === "object") ? params : ({}) }
        if (typeof callback === "function") {
            const p = Object.assign({}, _pending)
            p[id] = callback
            _pending = p
        }
        const line = JSON.stringify(req) + "\n"
        if (daemonProc.running) {
            try {
                daemonProc.write(line)
                return id
            } catch (_) {}
        }
        const q = _queue.slice()
        q.push(line)
        _queue = q
        if (!daemonProc.running) start()
        return id
    }

    function listPlugins(callback) {
        return rpcCall("plugin.list", {}, callback)
    }

    function callPlugin(pluginId, methodName, argText, callback) {
        return rpcCall("plugin.call", {
            plugin: String(pluginId || ""),
            method: String(methodName || "onTrigger"),
            arg: String(argText || "")
        }, callback)
    }

    function _flushQueue() {
        if (!daemonProc.running || _queue.length === 0) return
        const q = _queue.slice()
        _queue = []
        for (let i = 0; i < q.length; ++i) {
            try { daemonProc.write(q[i]) } catch (_) {}
        }
    }

    function _handleLine(line) {
        if (!line || !line.trim()) return
        let msg = null
        try { msg = JSON.parse(line) } catch (_) { return }
        if (!msg || typeof msg !== "object") return

        if (msg.event) {
            const ev = String(msg.event)
            if (ev === "core.ready") {
                const pNum = Number(msg.port)
                if (Number.isFinite(pNum) && pNum > 0) boundPort = Math.round(pNum)
                httpBase = (typeof msg.httpBase === "string" && msg.httpBase.length > 0)
                    ? msg.httpBase
                    : ("http://127.0.0.1:" + boundPort)
                ready = true
                wsUrl = String(msg.wsUrl || "")
                pluginsLoaded = Number(msg.pluginsLoaded) || 0
                daemonReady(wsUrl)
                _flushQueue()
            } else if (ev === "obs.state" && msg.data) {
                obsState = msg.data
                obsStateUpdated(obsState)
            }
            coreEvent(ev, msg.data || msg)
            return
        }

        const id = msg.id
        if (id !== undefined && _pending[id]) {
            const cb = _pending[id]
            const next = Object.assign({}, _pending)
            delete next[id]
            _pending = next
            try { cb(msg) } catch (_) {}
        }
    }

    Component.onCompleted: {
        if (!lab) start()
    }

    Process {
        id: daemonProc
        command: [
            client.binaryPath,
            "--stdio-bridge",
            "--host", Quickshell.env("EDGE_WEBDECK_LAN") === "1" ? "0.0.0.0" : "127.0.0.1",
            "--port", String(client.listenPort),
            "--plugins-dir", client.pluginsDir,
            "--cache-dir", client.cacheDir
        ]
        stdinEnabled: true
        onRunningChanged: {
            if (!running) {
                if (client.ready) console.warn("[EdgeDeck Core] edgedeck-core stopped:", client.lastError)
                else if (client.lastError) console.warn("[EdgeDeck Core] edgedeck-core failed to start:", client.lastError)
                client.ready = false
            }
        }
        stdout: SplitParser {
            onRead: line => client._handleLine(line)
        }
        stderr: SplitParser {
            onRead: line => {
                if (line && line.trim()) client.lastError = line.trim()
            }
        }
    }
}

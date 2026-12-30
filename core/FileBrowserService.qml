import QtQuick
import Quickshell
import Quickshell.Io

// Core singleton file/folder browser service (M05) backed by the native Tenor worker
// (`core/bin/file_browser_worker`). Available to all Deck widgets, modules & Studio panels.
Item {
    id: svc
    visible: false

    property string profileDir: ""
    property var i18n: null
    readonly property string workerBinary: Quickshell.shellDir + "/core/bin/file_browser_worker"
    readonly property string buildScript: Quickshell.shellDir + "/core/build-tenor.sh"
    readonly property string statePath: profileDir ? (profileDir + "/file-browser-state.json") : ""

    // Active overlay session state
    property bool opened: false
    property string target: "deck"       // "deck" | "studio"
    property string mode: "file"         // "file" | "files" | "folder"
    property string title: ""
    property string contextKey: ""
    property var extensions: []
    property bool thumbnails: true
    property string viewLayout: "grid"   // "grid" | "list" | "details"
    property bool showHidden: false
    property string searchQuery: ""

    // Current directory listing
    property string currentDir: ""
    property string parentDir: ""
    property var breadcrumbs: []
    property var shortcuts: []
    property var entries: []
    property bool truncated: false
    property var selectedPaths: []

    // Worker & loading state
    property bool loading: false
    property bool buildingWorker: false
    property bool workerReady: false
    property bool workerMissing: false
    property string errorMessage: ""

    property var _onPicked: null
    property var _onCancelled: null
    property var _pending: ({})
    property int _nextId: 1
    property var _queue: []
    property int _latestListReqId: 0
    property bool _autoBuildAttempted: false

    function open(options, onPicked, onCancelled) {
        const opts = (options && typeof options === "object") ? options : {}
        svc._onPicked = typeof onPicked === "function" ? onPicked : null
        svc._onCancelled = typeof onCancelled === "function" ? onCancelled : null
        svc.target = (opts.target === "studio") ? "studio" : "deck"
        svc.mode = (opts.mode === "folder" || opts.mode === "files") ? opts.mode : "file"
        svc.title = String(opts.title || "")
        svc.contextKey = String(opts.contextKey || "")
        svc.extensions = Array.isArray(opts.extensions) ? opts.extensions.slice() : []
        svc.thumbnails = opts.thumbnails !== undefined ? !!opts.thumbnails : (svc.mode !== "folder" && svc._hasImageExtensions(svc.extensions))
        svc.viewLayout = (opts.layout === "list" || opts.layout === "grid" || opts.layout === "details")
            ? opts.layout
            : (svc.thumbnails ? "grid" : "list")
        svc.showHidden = !!opts.showHidden
        svc.searchQuery = ""
        svc.selectedPaths = []
        svc.entries = []
        svc.breadcrumbs = []
        svc.errorMessage = ""
        svc.opened = true
        svc.navigate(String(opts.startDir || ""))
    }

    function _hasImageExtensions(exts) {
        if (!Array.isArray(exts) || exts.length === 0) return false
        for (let i = 0; i < exts.length; i++) {
            const e = String(exts[i] || "").toLowerCase()
            if (e === ".jpg" || e === ".jpeg" || e === ".png" || e === ".webp" || e === ".gif" || e === ".bmp" || e === ".svg")
                return true
        }
        return false
    }

    function navigate(dirPath) {
        svc.loading = true
        svc.errorMessage = ""
        svc.selectedPaths = []
        const req = {
            cmd: "list",
            dir: String(dirPath || ""),
            mode: svc.mode,
            extensions: svc.extensions,
            showHidden: svc.showHidden,
            search: svc.searchQuery,
            statePath: svc.statePath,
            contextKey: svc.contextKey
        }
        const reqId = _sendRpc(req, function(resp) {
            if (reqId !== svc._latestListReqId) return
            svc.loading = false
            if (resp && resp.ok) {
                svc.currentDir = String(resp.currentDir || "")
                svc.parentDir = String(resp.parentDir || "")
                svc.breadcrumbs = Array.isArray(resp.breadcrumbs) ? resp.breadcrumbs : []
                svc.shortcuts = Array.isArray(resp.shortcuts) ? resp.shortcuts : []
                svc.entries = Array.isArray(resp.entries) ? resp.entries : []
                svc.truncated = !!resp.truncated
                svc.errorMessage = ""
            } else {
                const err = (resp && resp.error) ? String(resp.error) : "read_error"
                if (err === "worker_missing" && !svc._autoBuildAttempted) {
                    svc._triggerAutoBuild()
                } else {
                    svc.errorMessage = err
                }
            }
        })
        svc._latestListReqId = reqId
    }

    function goParent() {
        if (parentDir && parentDir.length > 0 && parentDir !== currentDir)
            navigate(parentDir)
    }

    function refresh() {
        navigate(currentDir)
    }

    function setSearch(q) {
        const next = String(q || "")
        if (searchQuery === next) return
        searchQuery = next
        searchDebounce.restart()
    }

    function toggleShowHidden() {
        showHidden = !showHidden
        navigate(currentDir)
    }

    function setViewLayout(layout) {
        if (layout === "grid" || layout === "list" || layout === "details")
            viewLayout = layout
    }

    function toggleViewLayout() {
        if (viewLayout === "grid") viewLayout = "list"
        else if (viewLayout === "list") viewLayout = "details"
        else viewLayout = "grid"
    }

    function isSelected(pathStr) {
        return selectedPaths.indexOf(pathStr) >= 0
    }

    function toggleSelect(pathStr) {
        if (!pathStr) return
        if (mode === "files") {
            const next = selectedPaths.slice()
            const idx = next.indexOf(pathStr)
            if (idx >= 0) next.splice(idx, 1)
            else next.push(pathStr)
            selectedPaths = next
        } else {
            selectedPaths = [pathStr]
        }
    }

    function activateEntry(entry) {
        if (!entry || !entry.path) return
        if (entry.isDir) {
            navigate(entry.path)
            return
        }
        if (mode === "file") {
            selectedPaths = [entry.path]
            confirmSelection()
        } else if (mode === "files") {
            toggleSelect(entry.path)
        }
    }

    function confirmSelection() {
        let chosen = []
        if (mode === "folder") {
            if (currentDir) chosen = [currentDir]
        } else {
            chosen = selectedPaths.slice()
        }
        if (chosen.length === 0) return
        if (statePath && contextKey && currentDir) {
            _sendRpc({
                cmd: "save-state",
                statePath: statePath,
                contextKey: contextKey,
                dir: currentDir
            }, null)
        }
        const cb = _onPicked
        _closeInternal()
        if (cb) cb(chosen)
    }

    function cancel() {
        const cb = _onCancelled
        _closeInternal()
        if (cb) cb()
    }

    function _closeInternal() {
        searchDebounce.stop()
        opened = false
        loading = false
        _onPicked = null
        _onCancelled = null
        selectedPaths = []
    }

    Timer {
        id: searchDebounce
        interval: 160
        repeat: false
        onTriggered: if (svc.opened) svc.navigate(svc.currentDir)
    }

    function _ensureWorker() {
        if (workerProc.running) return true
        if (workerMissing) return false
        workerProc.running = true
        return true
    }

    function _sendRpc(payload, callback) {
        const id = _nextId++
        const req = Object.assign({}, payload, { id: id })
        _pending[id] = callback || null
        const line = JSON.stringify(req) + "\n"
        if (!_ensureWorker()) {
            delete _pending[id]
            if (callback) callback({ ok: false, error: "worker_missing" })
            return id
        }
        if (svc.workerReady && workerProc.running) {
            try {
                workerProc.write(line)
            } catch (e) {
                _queue.push(line)
            }
        } else {
            _queue.push(line)
        }
        return id
    }

    function _triggerAutoBuild() {
        if (_autoBuildAttempted || buildProc.running) return
        _autoBuildAttempted = true
        buildingWorker = true
        loading = true
        errorMessage = ""
        buildProc.running = true
    }

    Process {
        id: buildProc
        command: ["bash", svc.buildScript]
        onExited: (code) => {
            svc.buildingWorker = false
            if (code === 0) {
                svc.workerMissing = false
                if (svc.opened) svc.navigate(svc.currentDir)
            } else {
                svc.loading = false
                svc.errorMessage = "worker_build_failed"
            }
        }
    }

    Process {
        id: workerProc
        command: [svc.workerBinary]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const raw = String(line || "").trim()
                if (!raw.startsWith("{")) return
                try {
                    const data = JSON.parse(raw)
                    const id = data.id
                    if (id !== undefined && svc._pending[id]) {
                        const cb = svc._pending[id]
                        delete svc._pending[id]
                        if (cb) cb(data)
                    }
                } catch (e) {}
            }
        }
        onRunningChanged: {
            if (running) {
                svc.workerReady = true
                svc.workerMissing = false
                while (svc._queue.length > 0) {
                    const nextLine = svc._queue.shift()
                    try { workerProc.write(nextLine) } catch (e) { break }
                }
            } else {
                svc.workerReady = false
            }
        }
        onExited: (code) => {
            if (code === 127 || code === 255) {
                svc.workerMissing = true
            }
            const err = svc.workerMissing ? "worker_missing" : "worker_exited"
            const keys = Object.keys(svc._pending)
            for (let i = 0; i < keys.length; i++) {
                const cb = svc._pending[keys[i]]
                delete svc._pending[keys[i]]
                if (cb) cb({ ok: false, error: err })
            }
        }
    }

    Component.onDestruction: {
        if (workerProc.running) workerProc.running = false
    }
}

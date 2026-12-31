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
    property var coreDaemon: null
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
    property var filters: []             // [{ label, key, extensions: [...] }]
    property int activeFilterIndex: 0
    property bool thumbnails: true
    property string viewLayout: "grid"   // "grid" | "list" | "details"
    property bool showHidden: false
    property string searchQuery: ""
    property string sortBy: "name"       // "name" | "type" | "size" | "modified"
    property bool sortAsc: true

    // Current directory listing
    property string currentDir: ""
    property string parentDir: ""
    property var breadcrumbs: []
    property var shortcuts: []
    property var _rawEntries: []
    property var entries: []
    property bool truncated: false
    property var selectedPaths: []

    // Navigation history (Back / Forward)
    property var _history: []
    property int _historyIndex: -1
    readonly property bool canGoBack: _historyIndex > 0
    readonly property bool canGoForward: _historyIndex >= 0 && _historyIndex < (_history.length - 1)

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
        const baseExts = Array.isArray(opts.extensions) ? opts.extensions.slice() : []
        svc.filters = svc._buildFiltersForContext(opts.filters, baseExts, svc.contextKey, svc.mode)
        const defIdx = (typeof opts.defaultFilterIndex === "number" && opts.defaultFilterIndex >= 0 && opts.defaultFilterIndex < svc.filters.length)
            ? Math.floor(opts.defaultFilterIndex) : 0
        svc.activeFilterIndex = defIdx
        svc.extensions = (svc.filters.length > 0 && Array.isArray(svc.filters[defIdx].extensions))
            ? svc.filters[defIdx].extensions.slice()
            : baseExts
        svc.thumbnails = opts.thumbnails !== undefined ? !!opts.thumbnails : (svc.mode !== "folder" && svc._hasImageExtensions(svc.extensions))
        svc.viewLayout = (opts.layout === "list" || opts.layout === "grid" || opts.layout === "details")
            ? opts.layout
            : (svc.thumbnails ? "grid" : "list")
        svc.showHidden = !!opts.showHidden
        svc.searchQuery = ""
        svc.sortBy = "name"
        svc.sortAsc = true
        svc.selectedPaths = []
        svc._rawEntries = []
        svc.entries = []
        svc.breadcrumbs = []
        svc._history = []
        svc._historyIndex = -1
        svc.errorMessage = ""
        svc.opened = true
        svc.navigate(String(opts.startDir || ""), true)
    }

    function _buildFiltersForContext(customFilters, exts, ctxKey, mode) {
        if (mode === "folder") return []
        if (Array.isArray(customFilters) && customFilters.length > 0) {
            return customFilters.map(f => ({
                key: String(f.key || ""),
                label: String(f.label || ""),
                extensions: Array.isArray(f.extensions) ? f.extensions.slice() : []
            }))
        }
        const out = []
        if (Array.isArray(exts) && exts.length > 0) {
            let filterKey = "matching"
            if (ctxKey === "music_playlist") filterKey = "playlists"
            else if (ctxKey === "music_audio_files") filterKey = "audio"
            else if (ctxKey === "obs_appearance") filterKey = "images_jpg_png"
            else if (ctxKey === "streamdeck_image" || ctxKey === "music_backdrop") filterKey = "images_svg"
            else if (svc._hasImageExtensions(exts)) filterKey = "images"
            out.push({ key: filterKey, label: "", extensions: exts.slice() })
        }
        out.push({ key: "all", label: "", extensions: [] })
        return out
    }

    function setActiveFilter(idx) {
        const i = Math.floor(Number(idx))
        if (!Array.isArray(svc.filters) || i < 0 || i >= svc.filters.length) return
        if (svc.activeFilterIndex === i) return
        svc.activeFilterIndex = i
        svc.extensions = Array.isArray(svc.filters[i].extensions) ? svc.filters[i].extensions.slice() : []
        svc.navigate(svc.currentDir, false)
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

    function _sortEntries(list) {
        if (!Array.isArray(list) || list.length <= 1) return Array.isArray(list) ? list.slice() : []
        const by = svc.sortBy || "name"
        const mul = svc.sortAsc ? 1 : -1
        const copy = list.slice()
        copy.sort(function(a, b) {
            const ad = a && a.isDir ? 0 : 1
            const bd = b && b.isDir ? 0 : 1
            if (ad !== bd) return ad - bd
            if (by === "size") {
                const diff = (Number(a.size) || 0) - (Number(b.size) || 0)
                if (diff !== 0) return diff * mul
            } else if (by === "modified") {
                const diff = (Number(a.modifiedMs) || 0) - (Number(b.modifiedMs) || 0)
                if (diff !== 0) return diff * mul
            } else if (by === "type") {
                const ae = String(a.ext || "").toLowerCase()
                const be = String(b.ext || "").toLowerCase()
                if (ae !== be) return (ae < be ? -1 : 1) * mul
            }
            const an = String(a.name || "").toLowerCase()
            const bn = String(b.name || "").toLowerCase()
            if (an !== bn) return (an < bn ? -1 : 1) * mul
            return 0
        })
        return copy
    }

    function setSort(column) {
        const col = (column === "type" || column === "size" || column === "modified") ? column : "name"
        if (svc.sortBy === col) {
            svc.sortAsc = !svc.sortAsc
        } else {
            svc.sortBy = col
            svc.sortAsc = (col === "name" || col === "type")
        }
        svc.entries = svc._sortEntries(svc._rawEntries)
    }

    function navigate(dirPath, recordHistory) {
        const shouldRecord = recordHistory !== false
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
                const resolvedDir = String(resp.currentDir || "")
                svc.currentDir = resolvedDir
                svc.parentDir = String(resp.parentDir || "")
                svc.breadcrumbs = Array.isArray(resp.breadcrumbs) ? resp.breadcrumbs : []
                svc.shortcuts = Array.isArray(resp.shortcuts) ? resp.shortcuts : []
                svc._rawEntries = Array.isArray(resp.entries) ? resp.entries : []
                svc.entries = svc._sortEntries(svc._rawEntries)
                svc.truncated = !!resp.truncated
                svc.errorMessage = ""
                if (shouldRecord && resolvedDir) {
                    const curInHist = (svc._historyIndex >= 0 && svc._historyIndex < svc._history.length)
                        ? svc._history[svc._historyIndex] : ""
                    if (curInHist !== resolvedDir) {
                        const nextHist = svc._history.slice(0, svc._historyIndex + 1)
                        nextHist.push(resolvedDir)
                        if (nextHist.length > 50) nextHist.shift()
                        svc._history = nextHist
                        svc._historyIndex = nextHist.length - 1
                    }
                }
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

    function goBack() {
        if (!canGoBack) return
        _historyIndex = _historyIndex - 1
        navigate(_history[_historyIndex], false)
    }

    function goForward() {
        if (!canGoForward) return
        _historyIndex = _historyIndex + 1
        navigate(_history[_historyIndex], false)
    }

    function goParent() {
        if (parentDir && parentDir.length > 0 && parentDir !== currentDir)
            navigate(parentDir, true)
    }

    function refresh() {
        navigate(currentDir, false)
    }

    function setSearch(q) {
        const next = String(q || "")
        if (searchQuery === next) return
        searchQuery = next
        searchDebounce.restart()
    }

    function toggleShowHidden() {
        showHidden = !showHidden
        navigate(currentDir, false)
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
        if (coreDaemon && coreDaemon.ready && typeof coreDaemon.rpcCall === "function") {
            const cmd = String(payload.cmd || "")
            const method = cmd === "list" ? "fs.list" : (cmd === "save-state" ? "fs.saveState" : "")
            if (method) {
                const reqId = _nextId++
                coreDaemon.rpcCall(method, payload, function(resp) {
                    if (!callback) return
                    if (resp && resp.ok && resp.result) callback(Object.assign({ ok: true }, resp.result))
                    else callback({ ok: false, error: (resp && resp.error) ? resp.error : "core_error" })
                })
                return reqId
            }
        }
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

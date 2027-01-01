import QtQuick

// Shell-level pool of stable DashboardStore instances for secondary displays.
// Each secondary display keeps one persistent in-memory store for the active
// profile so switching which display is edited in Studio (or toggling between
// fullscreen and windowed mode) never tears down live widgets or audio routes.
Item {
    id: pool
    visible: false
    property var globalSource: null
    property var storesByOutput: ({})
    property var stores: []
    property int revision: 0

    Component {
        id: storeComp
        DashboardStore {}
    }

    function _applyGlobalsToStore(s) {
        if (!s || !globalSource) return
        if (Array.isArray(globalSource.customThemes)) {
            const nextCustomJson = JSON.stringify(globalSource.customThemes)
            const curCustomJson = Array.isArray(s.customThemes) ? JSON.stringify(s.customThemes) : ""
            if (curCustomJson !== nextCustomJson)
                s.customThemes = globalSource.customThemes.slice()
        }
        if (typeof globalSource.themeIndex === "number" && s.themeIndex !== globalSource.themeIndex)
            s.themeIndex = globalSource.themeIndex
        if (globalSource.globalSettings && typeof globalSource.globalSettings === "object") {
            const nextJson = JSON.stringify(globalSource.globalSettings)
            const curJson = s.globalSettings && typeof s.globalSettings === "object" ? JSON.stringify(s.globalSettings) : ""
            if (curJson !== nextJson)
                s.globalSettings = Object.assign({}, globalSource.globalSettings)
        }
    }

    function syncGlobals() {
        if (!globalSource) return
        for (let i = 0; i < stores.length; ++i)
            _applyGlobalsToStore(stores[i])
        revision++
    }

    function _bumpRevision() {
        revision++
    }

    function _rebuildList() {
        const list = []
        const keys = Object.keys(storesByOutput)
        for (let i = 0; i < keys.length; ++i) {
            const s = storesByOutput[keys[i]]
            if (s) list.push(s)
        }
        stores = list
        revision++
    }

    function storeFor(output) {
        revision
        if (!output || typeof output !== "string") return null
        return Object.prototype.hasOwnProperty.call(storesByOutput, output) ? storesByOutput[output] : null
    }

    function ensureStore(output, path, allowEmpty) {
        if (!output || typeof output !== "string" || !path || typeof path !== "string") return null
        const existing = Object.prototype.hasOwnProperty.call(storesByOutput, output) ? storesByOutput[output] : null
        if (existing) {
            existing.allowEmptyPages = allowEmpty !== false
            if (existing.configPath !== path) {
                existing.reloadFromPath(path)
                revision++
            }
            _applyGlobalsToStore(existing)
            return existing
        }
        const created = storeComp.createObject(pool, {
            allowEmptyPages: allowEmpty !== false,
            configPath: ""
        })
        if (!created) return null
        created.revisionChanged.connect(pool._bumpRevision)
        created.reloadFromPath(path)
        _applyGlobalsToStore(created)
        const next = Object.assign({}, storesByOutput)
        next[output] = created
        storesByOutput = next
        _rebuildList()
        return created
    }

    function reloadOutput(output, path, allowEmpty) {
        if (!output || typeof output !== "string" || !path || typeof path !== "string") return null
        const existing = Object.prototype.hasOwnProperty.call(storesByOutput, output) ? storesByOutput[output] : null
        if (!existing) return ensureStore(output, path, allowEmpty)
        existing.allowEmptyPages = allowEmpty !== false
        existing.reloadFromPath(path)
        _applyGlobalsToStore(existing)
        revision++
        return existing
    }

    function flushAll() {
        for (let i = 0; i < stores.length; ++i) {
            const s = stores[i]
            if (s && s.ready && typeof s.flushToDisk === "function") s.flushToDisk()
        }
    }

    function clearAll() {
        flushAll()
        const old = stores
        storesByOutput = ({})
        stores = []
        revision++
        for (let i = 0; i < old.length; ++i) {
            if (old[i] && typeof old[i].destroy === "function") old[i].destroy()
        }
    }
}

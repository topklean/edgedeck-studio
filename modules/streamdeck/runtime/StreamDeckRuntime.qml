pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../StreamDeck.js" as SD
import "../../../widgets/ObsMacro.js" as ObsMacro
import "../../../core/MacroRegistry.js" as MacroReg

// Shell lifetime M05 service bridge + persistent M06 HID worker manager.
// Never duplicates OBS, PipeWire, MusicService or DashboardStore instances.
Singleton {
    id: runtime
    readonly property QtObject instance: runtime

    property bool started: false
    readonly property bool lab: !!Quickshell.env("EDGE_LAB")
    readonly property bool available: started && !lab
    property var host: null

    property var config: SD.defaultConfig()
    property int configRevision: 0
    property bool configLoaded: false
    property bool configDirty: false
    property int liveRevision: 0

    property var macrosConfig: MacroReg.defaultStore()
    property int macrosRevision: 0
    property bool macrosLoaded: false
    property bool macrosDirty: false
    property string profileDir: ""
    property bool macroWorkerReady: false
    property bool macroWorkerBuilding: false
    property bool _macroAutoBuildAttempted: false
    property int _macroRpcNextId: 1
    property var _macroRpcPending: ({})
    property var _macroRpcQueue: []
    property string _activeRunId: ""
    property var _activeRunCtx: ({})
    readonly property bool coreDaemonReady: !!(host && host.coreDaemon && host.coreDaemon.ready)
    readonly property string macroEngine: (coreDaemonReady || macroWorkerReady) ? "tenor" : "fallback"
    readonly property string macroWorkerBinary: Quickshell.shellDir + "/core/bin/macro_worker"
    readonly property string macroBuildScript: Quickshell.shellDir + "/core/build-tenor.sh"
    property var deviceArtworks: ({})
    property int deviceArtworksRevision: 0
    property string _runningMacroId: ""
    property int _runningMacroStep: 0
    property int _runningMacroOrigIndex: -1
    property int _runningMacroTotal: 0
    property double _runningMacroWaitUntilMs: 0
    property bool _runningMacroStateB: false
    readonly property string runningMacroId: _runningMacroId
    readonly property int runningMacroStep: _runningMacroStep
    readonly property int runningMacroOrigIndex: _runningMacroOrigIndex
    readonly property int runningMacroTotal: _runningMacroTotal
    readonly property double runningMacroWaitUntilMs: _runningMacroWaitUntilMs
    readonly property bool runningMacroStateB: _runningMacroStateB

    property var _undoStack: []
    property var _redoStack: []
    readonly property int maxUndoDepth: 10
    readonly property int undoCount: _undoStack.length
    readonly property int redoCount: _redoStack.length
    readonly property bool canUndo: _undoStack.length > 0
    readonly property bool canRedo: _redoStack.length > 0

    property var _pageHistoryBySerial: ({})
    property var _sleepingBySerial: ({})
    property bool _groupedWake: false
    property var _switchStateByKey: ({})
    property var _timersByKey: ({})
    property var _multiQueue: []
    property var _sysQueue: []

    property var physicalDevices: []
    property var pluginActions: []
    property var workerStatus: ({
        available: false,
        mock: false,
        missing: [],
        udevWarning: false,
        error: "",
        pythonExecutable: "",
        venvPath: "",
        rsvgAvailable: false
    })

    readonly property bool needsObs: {
        void configRevision
        return SD.configNeedsObs(config, pluginActions)
    }
    readonly property bool needsMusic: {
        void configRevision
        return SD.configNeedsMusic(config)
    }

    readonly property bool useNativeHid: !!(typeof Quickshell.nativeHidAvailable === "boolean" && Quickshell.nativeHidAvailable && Quickshell.env("EDGE_LEGACY_STREAMDECK") !== "1")

    function startup(shellHost) {
        host = shellHost || null
        if (!lab) {
            started = true
            pluginDiscovery.running = true
            artworkListProc.running = true
            reloadForProfile()
            if (useNativeHid && typeof Quickshell.startStreamDeckMonitor === "function") {
                workerStatus = {
                    available: true,
                    mock: false,
                    missing: [],
                    udevWarning: false,
                    error: "",
                    pythonExecutable: "native-hidapi",
                    venvPath: "",
                    rsvgAvailable: true
                }
                Quickshell.startStreamDeckMonitor()
            } else {
                worker.running = true
            }
            _ensureMacroWorker()
        }
    }

    function shutdown() {
        flushConfig()
        if (useNativeHid && typeof Quickshell.stopStreamDeckMonitor === "function") {
            Quickshell.stopStreamDeckMonitor()
        }
        if (worker.running) {
            try { worker.write(JSON.stringify({ type: "shutdown" }) + "\n") } catch (_) {}
        }
        if (macroWorker.running) {
            try { macroWorker.write(JSON.stringify({ id: 0, cmd: "cancel" }) + "\n") } catch (_) {}
            macroWorker.running = false
        }
    }

    function _macrosFilePath() {
        const dir = profileDir || (host && host.fileBrowser ? host.fileBrowser.profileDir : "")
        return dir ? (dir + "/macros.json") : ""
    }

    function _ensureMacroWorker() {
        if (lab) return
        if (coreDaemonReady) {
            if (macroWorker.running) macroWorker.running = false
            const p = _macrosFilePath()
            if (p && !macrosDirty) _loadMacrosViaTenor(p)
            return
        }
        if (!macroWorker.running && !macroWorkerBuilding) {
            macroWorker.running = true
            _sendMacroRpc({ cmd: "ping" }, function(resp) {
                if (resp && resp.ok) {
                    macroWorkerReady = true
                    const p = _macrosFilePath()
                    if (p && !macrosDirty) _loadMacrosViaTenor(p)
                }
            })
        }
    }

    onCoreDaemonReadyChanged: {
        if (coreDaemonReady && macroWorker.running) {
            macroWorker.running = false
        }
    }

    function _sendMacroRpc(payload, callback) {
        if (coreDaemonReady && host && host.coreDaemon && typeof host.coreDaemon.rpcCall === "function") {
            const cmd = String(payload.cmd || "")
            const methodMap = { load: "macros.load", save: "macros.save", run: "macros.run", cancel: "macros.cancel", ping: "core.ping" }
            const method = methodMap[cmd]
            if (method) {
                return host.coreDaemon.rpcCall(method, payload, function(resp) {
                    if (!callback) return
                    if (resp && resp.ok && resp.result) callback(Object.assign({ ok: true }, resp.result))
                    else callback({ ok: false, error: (resp && resp.error) ? resp.error : "core_error" })
                })
            }
        }
        const id = _macroRpcNextId
        _macroRpcNextId = id + 1
        const req = Object.assign({ id: id }, payload)
        if (typeof callback === "function") {
            const p = Object.assign({}, _macroRpcPending)
            p[id] = callback
            _macroRpcPending = p
        }
        const line = JSON.stringify(req) + "\n"
        if (macroWorker.running) {
            try {
                macroWorker.write(line)
                return id
            } catch (_) {}
        }
        const q = _macroRpcQueue.slice()
        q.push(line)
        _macroRpcQueue = q
        if (!macroWorker.running && !macroWorkerBuilding) macroWorker.running = true
        return id
    }

    function _flushMacroRpcQueue() {
        if (!macroWorker.running || _macroRpcQueue.length === 0) return
        const q = _macroRpcQueue.slice()
        _macroRpcQueue = []
        for (let i = 0; i < q.length; ++i) {
            try { macroWorker.write(q[i]) } catch (_) {}
        }
    }

    function _loadMacrosViaTenor(path) {
        if (!path || (!coreDaemonReady && !macroWorkerReady)) return false
        _sendMacroRpc({ cmd: "load", path: path }, function(resp) {
            if (resp && resp.ok && resp.macros) {
                runtime.macrosConfig = MacroReg.normalizeStore(resp.macros)
                runtime.macrosLoaded = true
                runtime.macrosRevision += 1
                runtime.scheduleSyncKeys()
            }
        })
        return true
    }

    function reloadForProfile() {
        if (lab) return
        saveTimer.stop()
        macrosSaveTimer.stop()
        configDirty = false
        macrosDirty = false
        _undoStack = []
        _redoStack = []
        if (coreDaemonReady && host && host.coreDaemon && typeof host.coreDaemon.rpcCall === "function") {
            host.coreDaemon.rpcCall("sd.config.load", {}, function(resp) {
                if (resp && resp.ok && resp.result && resp.result.exists && resp.result.config) {
                    runtime.config = SD.normalizeConfig(resp.result.config)
                    runtime.configLoaded = true
                    runtime.configRevision += 1
                    if (runtime.useNativeHid && Array.isArray(runtime.physicalDevices) && runtime.physicalDevices.length > 0) {
                        runtime._reconcilePhysicalDevices(runtime.physicalDevices)
                    }
                    runtime._ensureWeatherKeysFetched(false)
                    runtime.scheduleSyncKeys()
                } else {
                    runtime.configLoaded = true
                    if (runtime.useNativeHid && Array.isArray(runtime.physicalDevices) && runtime.physicalDevices.length > 0) {
                        runtime._reconcilePhysicalDevices(runtime.physicalDevices)
                    }
                    runtime._ensureWeatherKeysFetched(false)
                    runtime.scheduleSyncKeys()
                }
            })
        } else {
            configLoader.running = false
            configLoader.running = true
        }
        const mPath = _macrosFilePath()
        if ((coreDaemonReady || macroWorkerReady) && mPath) {
            _loadMacrosViaTenor(mPath)
        } else {
            macrosLoader.running = false
            macrosLoader.running = true
        }
    }

    function flushConfig() {
        if (lab) return
        if (configDirty) {
            saveTimer.stop()
            _runSave()
        }
        if (macrosDirty) {
            macrosSaveTimer.stop()
            _runSaveMacros()
        }
    }

    function _commitMacros(nextStore) {
        macrosConfig = MacroReg.normalizeStore(nextStore)
        macrosRevision += 1
        macrosDirty = true
        if (!lab) macrosSaveTimer.restart()
        scheduleSyncKeys()
    }

    function _runSaveMacros() {
        if (!macrosDirty || lab) return
        macrosDirty = false
        const mPath = _macrosFilePath()
        if ((coreDaemonReady || macroWorkerReady) && mPath) {
            _sendMacroRpc({ cmd: "save", path: mPath, macros: macrosConfig })
            return
        }
        macrosSaver.payload = JSON.stringify(macrosConfig) + "\n"
        macrosSaver.running = false
        macrosSaver.running = true
    }

    function macrosList() {
        void macrosRevision
        return macrosConfig && Array.isArray(macrosConfig.macros) ? macrosConfig.macros : []
    }

    function createMacro(name, mode) {
        const res = MacroReg.createMacro(macrosConfig, name, mode)
        _commitMacros(res.store)
        return res.macro
    }

    function duplicateMacro(macroId, copySuffix) {
        if (!macroId) return null
        const res = MacroReg.duplicateMacro(macrosConfig, macroId, copySuffix)
        if (!res.macro) return null
        _commitMacros(res.store)
        return res.macro
    }

    function convertObsMacroToShared(title, obsSteps) {
        const convertedSteps = MacroReg.convertObsMacroSteps(obsSteps)
        const name = (typeof title === "string" && title.trim()) ? title.trim() : "Macro OBS"
        const res = MacroReg.createMacro(macrosConfig, name, "sequence")
        const enriched = Object.assign({}, res.macro, {
            category: "obs",
            color: "#6366f1",
            steps: convertedSteps
        })
        _commitMacros(MacroReg.upsertMacro(res.store, enriched))
        return enriched
    }

    function updateMacro(macroObj) {
        if (!macroObj || !macroObj.id) return false
        _commitMacros(MacroReg.upsertMacro(macrosConfig, macroObj))
        return true
    }

    function deleteMacro(macroId) {
        if (!macroId) return false
        if (_runningMacroId === macroId) stopRunningMacro()
        _commitMacros(MacroReg.removeMacro(macrosConfig, macroId))
        return true
    }

    function macroUsageSummary(macroId) {
        void configRevision
        void macrosRevision
        const id = String(macroId || "")
        if (!id) return { total: 0, streamDeckKeys: 0, deckWidgets: 0 }
        let sdCount = 0
        const devs = config && config.devices ? config.devices : {}
        const serials = Object.keys(devs)
        for (let i = 0; i < serials.length; ++i) {
            const dev = devs[serials[i]]
            const pages = dev && Array.isArray(dev.pages) ? dev.pages : []
            for (let p = 0; p < pages.length; ++p) {
                const keys = pages[p] && pages[p].keys ? pages[p].keys : {}
                const kIds = Object.keys(keys)
                for (let k = 0; k < kIds.length; ++k) {
                    const kc = keys[kIds[k]]
                    if (!kc) continue
                    if ((kc.actionType === "macro_run" || kc.actionType === "macro_switch") && kc.params && String(kc.params.macroId || "") === id)
                        sdCount += 1
                }
            }
        }
        let deckCount = 0
        const st = host && host.store ? host.store : null
        if (st && st.pages && typeof st.pages.count === "number") {
            for (let p = 0; p < st.pages.count; ++p) {
                const pg = st.pages.get(p)
                const widgets = pg && pg.widgets ? pg.widgets : null
                if (!widgets || typeof widgets.count !== "number") continue
                for (let w = 0; w < widgets.count; ++w) {
                    const wg = widgets.get(w)
                    if (!wg || wg.kind !== "plugin_action") continue
                    const rawPrefs = wg.pluginSettingsJson || ""
                    if (rawPrefs.indexOf(id) >= 0) {
                        try {
                            const parsed = JSON.parse(rawPrefs)
                            const pa = parsed && parsed.plugin_action ? parsed.plugin_action : parsed
                            if (pa && (pa.actionId === "macro_run" || pa.actionId === "macro_switch") && pa.paramsJson) {
                                const pp = JSON.parse(pa.paramsJson)
                                if (pp && String(pp.macroId || "") === id) deckCount += 1
                            }
                        } catch (_) {}
                    }
                }
            }
        }
        return { total: sdCount + deckCount, streamDeckKeys: sdCount, deckWidgets: deckCount }
    }

    function testMacro(macroId, stateB) {
        const m = MacroReg.findMacro(macrosConfig, macroId)
        if (!m) return false
        const useB = m.mode === "switch" && !!stateB
        const steps = useB ? m.stepsB : m.steps
        if (!Array.isArray(steps) || steps.length === 0) return false
        _runningMacroStateB = useB
        _enqueueMultiSteps(steps, { source: "studio_test" }, m.id)
        return true
    }

    function stopRunningMacro() {
        return _cancelRunningMacro()
    }

    function rescan() {
        if (!available) return false
        if (useNativeHid) {
            if (typeof Quickshell.rescanStreamDecks === "function") {
                Quickshell.rescanStreamDecks()
                return true
            }
            return false
        }
        if (!worker.running) {
            worker.running = true
            return true
        }
        try {
            worker.write(JSON.stringify({ type: "rescan" }) + "\n")
            return true
        } catch (_) {
            return false
        }
    }

    function _commitConfig(nextCfg, recordUndo) {
        const shouldRecord = recordUndo !== false
        if (shouldRecord) {
            const prevSnapshot = SD.cloneConfig(config)
            const stack = _undoStack.slice()
            stack.push(prevSnapshot)
            if (stack.length > maxUndoDepth) stack.shift()
            _undoStack = stack
            if (_redoStack.length > 0) _redoStack = []
        }
        config = SD.normalizeConfig(nextCfg)
        configRevision += 1
        configDirty = true
        saveTimer.restart()
        scheduleSyncKeys()
    }

    function undo() {
        if (_undoStack.length === 0) return false
        const stack = _undoStack.slice()
        const prev = stack.pop()
        const redo = _redoStack.slice()
        redo.push(SD.cloneConfig(config))
        if (redo.length > maxUndoDepth) redo.shift()
        _undoStack = stack
        _redoStack = redo
        _commitConfig(prev, false)
        return true
    }

    function redo() {
        if (_redoStack.length === 0) return false
        const redo = _redoStack.slice()
        const next = redo.pop()
        const stack = _undoStack.slice()
        stack.push(SD.cloneConfig(config))
        if (stack.length > maxUndoDepth) stack.shift()
        _undoStack = stack
        _redoStack = redo
        _commitConfig(next, false)
        return true
    }

    function _runSave() {
        if (!configDirty || lab) return
        configDirty = false
        if (coreDaemonReady && host && host.coreDaemon && typeof host.coreDaemon.rpcCall === "function") {
            host.coreDaemon.rpcCall("sd.config.save", { config: config }, function() {})
            return
        }
        configSaver.payload = JSON.stringify(config) + "\n"
        configSaver.running = false
        configSaver.running = true
    }

    function allDevices() {
        void configRevision
        const list = []
        const seen = {}
        const phys = Array.isArray(physicalDevices) ? physicalDevices : []
        for (let i = 0; i < phys.length; ++i) {
            const p = phys[i]
            if (!p || !p.serial) continue
            seen[p.serial] = true
            const devCfg = config.devices && config.devices[p.serial] ? config.devices[p.serial] : null
            const mInfo = SD.modelInfo(p.model)
            list.push({
                serial: p.serial,
                model: p.model || mInfo.id,
                name: p.name || mInfo.name,
                label: devCfg && devCfg.label ? devCfg.label : (p.name || mInfo.name),
                cols: p.cols || mInfo.cols,
                rows: p.rows || mInfo.rows,
                keys: p.keys || mInfo.keys,
                keySize: p.keySize || mInfo.keySize,
                dials: p.dials !== undefined ? p.dials : (mInfo.dials || 0),
                touchWidth: p.touchWidth !== undefined ? p.touchWidth : (mInfo.touchWidth || 0),
                touchHeight: p.touchHeight !== undefined ? p.touchHeight : (mInfo.touchHeight || 0),
                connected: true,
                supported: p.supported !== false,
                virtual: false,
                enabled: devCfg ? devCfg.enabled !== false : true,
                mock: !!p.mock,
                brightness: devCfg ? devCfg.brightness : 75
            })
        }
        const cfgDevices = config && config.devices ? config.devices : {}
        const serials = Object.keys(cfgDevices)
        for (let j = 0; j < serials.length; ++j) {
            const s = serials[j]
            if (seen[s]) continue
            const d = cfgDevices[s]
            const mInfo = SD.deviceModelInfo(d)
            list.push({
                serial: s,
                model: mInfo.id,
                name: mInfo.name,
                label: d.label || mInfo.name,
                cols: mInfo.cols,
                rows: mInfo.rows,
                keys: mInfo.keys,
                keySize: mInfo.keySize,
                dials: mInfo.dials || 0,
                touchWidth: mInfo.touchWidth || 0,
                touchHeight: mInfo.touchHeight || 0,
                connected: false,
                supported: true,
                virtual: !!d.virtual,
                enabled: d.enabled !== false,
                mock: false,
                brightness: d.brightness
            })
        }
        return list
    }

    function addVirtualDevice(modelId, label, customCols, customRows) {
        const serial = SD.nextVirtualSerial(config)
        const mInfo = SD.modelInfo(modelId)
        const cleanLabel = (typeof label === "string" && label.trim()) ? label.trim() : (mInfo.name + " (Virtuel)")
        let next = SD.ensureDeviceConfig(config, serial, mInfo.id, cleanLabel, true)
        if (mInfo.id === "custom" && (customCols !== undefined || customRows !== undefined)) {
            next = SD.setDeviceGrid(next, serial, customCols !== undefined ? customCols : mInfo.cols, customRows !== undefined ? customRows : mInfo.rows)
        }
        _commitConfig(next)
        return serial
    }

    function setDeviceGrid(serial, cols, rows) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.setDeviceGrid(config, serial, cols, rows))
        return true
    }

    function removeVirtualDevice(serial) {
        const next = SD.cloneConfig(config)
        if (!next.devices[serial] || !next.devices[serial].virtual) return false
        delete next.devices[serial]
        _commitConfig(next)
        return true
    }

    function removeOfflineDevice(serial) {
        const s = String(serial || "").trim()
        if (!s || !config.devices || !config.devices[s] || config.devices[s].virtual) return false
        const phys = Array.isArray(physicalDevices) ? physicalDevices : []
        for (let i = 0; i < phys.length; ++i) {
            if (phys[i] && String(phys[i].serial || "") === s) return false
        }
        const next = SD.cloneConfig(config)
        delete next.devices[s]
        _commitConfig(next)
        return true
    }

    function activeDevices() {
        return allDevices().filter(d => d && d.enabled !== false && d.supported !== false)
    }

    function setDeviceEnabled(serial, enabled) {
        const next = SD.cloneConfig(config)
        if (!next.devices[serial]) return false
        const nextEnabled = !!enabled
        next.devices[serial].enabled = nextEnabled
        if (_sleepingBySerial[serial]) {
            const sl = Object.assign({}, _sleepingBySerial)
            delete sl[serial]
            _sleepingBySerial = sl
        }
        _commitConfig(next)
        if (!nextEnabled) {
            syncTimer.stop()
            _sendWorker({ type: "blank", serial: serial })
        } else {
            _sendWorker({ type: "set_brightness", serial: serial, brightness: next.devices[serial].brightness })
            scheduleSyncKeys()
        }
        return true
    }

    function setDeviceLabel(serial, label) {
        const next = SD.cloneConfig(config)
        if (!next.devices[serial]) return false
        next.devices[serial].label = String(label || "").trim().slice(0, 48)
        _commitConfig(next)
        return true
    }

    function setDeviceBrightness(serial, brightness) {
        const clamped = SD.clampBrightness(brightness)
        const next = SD.cloneConfig(config)
        let isEnabled = true
        if (next.devices[serial]) {
            next.devices[serial].brightness = clamped
            isEnabled = next.devices[serial].enabled !== false
            _commitConfig(next)
        }
        if (isEnabled && !_sleepingBySerial[serial]) {
            _sendWorker({ type: "set_brightness", serial: serial, brightness: clamped })
        }
        return true
    }

    function setDevicePage(serial, pageId, recordHistory) {
        const next = SD.cloneConfig(config)
        const dev = next.devices[serial]
        if (!dev) return false
        const found = dev.pages.find(p => p.id === pageId)
        if (!found) return false
        if (recordHistory && dev.activePageId && dev.activePageId !== found.id) {
            const hist = Object.assign({}, _pageHistoryBySerial)
            const stack = Array.isArray(hist[serial]) ? hist[serial].slice() : []
            stack.push(dev.activePageId)
            if (stack.length > 16) stack.shift()
            hist[serial] = stack
            _pageHistoryBySerial = hist
        }
        dev.activePageId = found.id
        _commitConfig(next, false)
        return true
    }

    function addPage(serial, name) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.addDevicePage(config, serial, name))
        return true
    }

    function duplicatePage(serial, pageId) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.duplicateDevicePage(config, serial, pageId))
        return true
    }

    function movePage(serial, pageId, delta) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.moveDevicePage(config, serial, pageId, delta))
        return true
    }

    function movePageTo(serial, pageId, targetIndex) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.moveDevicePageTo(config, serial, pageId, targetIndex))
        return true
    }

    function removePage(serial, pageId) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.removeDevicePage(config, serial, pageId))
        return true
    }

    function renamePage(serial, pageId, name) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.renameDevicePage(config, serial, pageId, name))
        return true
    }

    function setKey(serial, pageId, keyIndex, keyPatch) {
        if (!config.devices || !config.devices[serial]) return false
        _commitConfig(SD.setKeyConfig(config, serial, pageId, keyIndex, keyPatch))
        if (keyPatch && (keyPatch.actionType === "sd_weather" || (keyPatch.params && (keyPatch.params.lat !== undefined || keyPatch.params.units !== undefined)))) {
            _ensureWeatherKeysFetched(false)
        }
        return true
    }

    function setKeysBatch(serial, pageId, updates) {
        if (!config.devices || !config.devices[serial] || !Array.isArray(updates) || updates.length === 0) return false
        _commitConfig(SD.setKeysBatch(config, serial, pageId, updates))
        return true
    }

    function clearKey(serial, pageId, keyIndex) {
        return setKey(serial, pageId, keyIndex, SD.defaultKey())
    }

    function clearKeysBatch(serial, pageId, indices) {
        if (!config.devices || !config.devices[serial] || !Array.isArray(indices) || indices.length === 0) return false
        _commitConfig(SD.clearKeysBatch(config, serial, pageId, indices))
        return true
    }

    function swapKeys(serial, pageId, fromIndex, toIndex) {
        if (!config.devices || !config.devices[serial]) return false
        if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0) return false
        _commitConfig(SD.swapOrMoveKeys(config, serial, pageId, fromIndex, toIndex))
        return true
    }

    function setDial(serial, pageId, dialIndex, dialPatch) {
        if (!config.devices || !config.devices[serial] || dialIndex < 0 || dialIndex > 3) return false
        _commitConfig(SD.setDialConfig(config, serial, pageId, dialIndex, dialPatch))
        return true
    }

    function clearDial(serial, pageId, dialIndex) {
        return setDial(serial, pageId, dialIndex, SD.defaultDial())
    }

    // --- Live M05 state snapshot (read-only observation of single Deck services) ---
    function liveStateSnapshot(serial) {
        void liveRevision
        const h = host
        const audioMutedByKey = {}
        const audioVolumeByKey = {}
        if (h && Array.isArray(h.audioNodes) && typeof h.audioKey === "function") {
            for (let i = 0; i < h.audioNodes.length; ++i) {
                const n = h.audioNodes[i]
                if (!n || !n.audio) continue
                const k = h.audioKey(n)
                audioMutedByKey[k] = !!n.audio.muted
                if (Number.isFinite(n.audio.volume)) audioVolumeByKey[k] = n.audio.volume
            }
        }
        const devCfg = serial && config.devices ? config.devices[serial] : null
        const pages = devCfg && Array.isArray(devCfg.pages) ? devCfg.pages : []
        const curPid = devCfg ? String(devCfg.activePageId || "page-1") : "page-1"
        let curPageIdx = 0
        let curPageName = ""
        for (let pi = 0; pi < pages.length; ++pi) {
            if (pages[pi] && pages[pi].id === curPid) {
                curPageIdx = pi
                curPageName = String(pages[pi].name || "")
                break
            }
        }
        const histStack = serial && Array.isArray(_pageHistoryBySerial[serial]) ? _pageHistoryBySerial[serial] : []
        const music = h && h.musicService ? h.musicService : null
        const track = music && music.currentTrack ? music.currentTrack : null
        const dash = h && typeof h.profileGlobalStore === "function" ? h.profileGlobalStore() : null
        const macroRemMs = (_runningMacroId && _runningMacroWaitUntilMs > 0)
            ? Math.max(0, Math.round(_runningMacroWaitUntilMs - Date.now())) : 0
        return {
            obs: h && h.obs ? h.obs : ({}),
            obsMacro: h && h.obsMacro ? h.obsMacro : ({}),
            macrosById: MacroReg.macrosMap(macrosConfig),
            runningMacroId: _runningMacroId,
            runningMacroStep: _runningMacroStep,
            runningMacroTotal: _runningMacroTotal,
            runningMacroRemainingMs: macroRemMs,
            audioMutedByKey: audioMutedByKey,
            audioVolumeByKey: audioVolumeByKey,
            musicPlaying: !!(music && music.isPlaying),
            musicTrackTitle: track && track.title ? String(track.title) : "",
            deckCurrentPage: dash ? String(dash.currentPage || "") : "",
            overviewOpen: !!(h && h.overviewOpen),
            studioOpen: !!(h && h.studioOpen),
            sdCurrentPageId: curPid,
            sdCurrentPageIndex: curPageIdx,
            sdCurrentPageName: curPageName,
            sdPageCount: pages.length,
            sdCanBack: histStack.length > 0,
            sdBrightness: devCfg ? devCfg.brightness : 75,
            sdSleeping: !!(serial && _sleepingBySerial[serial]),
            sdAllSleeping: _allDevicesSleeping(),
            cameras: h && h.cameraService && typeof h.cameraService.activeCameras === "function"
                ? h.cameraService.activeCameras()
                : (h && h.cameraService && typeof h.cameraService.allCameras === "function" ? h.cameraService.allCameras() : []),
            weatherForecasts: h && h.weatherService ? (h.weatherService.revision, h.weatherService._forecasts || ({})) : ({}),
            activeProfileId: h && h.profiles ? String(h.profiles.activeId || "") : "",
            switchStates: _switchStateByKey,
            timers: _timersByKey,
            nowMs: Date.now()
        }
    }

    function searchWeatherCity(query, lang, callback) {
        const ws = host && host.weatherService ? host.weatherService : null
        if (!ws || typeof ws.searchCity !== "function") {
            if (callback) callback([])
            return
        }
        ws.searchCity(query, lang, callback)
    }

    function _ensureWeatherKeysFetched(forceRefresh) {
        const ws = host && host.weatherService ? host.weatherService : null
        if (!ws || typeof ws.fetchWeather !== "function" || !config || !config.devices) return
        const seen = {}
        const serials = Object.keys(config.devices)
        for (let i = 0; i < serials.length; ++i) {
            const dev = config.devices[serials[i]]
            if (!dev || !Array.isArray(dev.pages)) continue
            for (let pi = 0; pi < dev.pages.length; ++pi) {
                const pg = dev.pages[pi]
                if (!pg || !pg.keys) continue
                const keyIds = Object.keys(pg.keys)
                for (let ki = 0; ki < keyIds.length; ++ki) {
                    const k = pg.keys[keyIds[ki]]
                    if (!k || k.actionType !== "sd_weather") continue
                    const p = k.params || {}
                    const lat = Number.isFinite(Number(p.lat)) ? Number(p.lat) : 48.8566
                    const lon = Number.isFinite(Number(p.lon)) ? Number(p.lon) : 2.3522
                    const units = p.units === "imperial" ? "imperial" : "metric"
                    const dedup = lat + "," + lon + "|" + units
                    if (seen[dedup]) continue
                    seen[dedup] = true
                    ws.fetchWeather(lat, lon, units, 15, !!forceRefresh)
                }
            }
        }
    }

    function profilesList() {
        const list = host && host.profiles && Array.isArray(host.profiles.profiles) ? host.profiles.profiles : []
        return list.map(p => ({ id: String(p.id || ""), name: String(p.name || p.id || "") })).filter(p => p.id.length > 0)
    }

    // --- Context lists for Studio key inspector ---
    function obsScenes() {
        const o = host && host.obs ? host.obs : null
        return o && Array.isArray(o.scenes) ? o.scenes : []
    }

    function obsInputs() {
        const o = host && host.obs ? host.obs : null
        return o && Array.isArray(o.inputs) ? o.inputs : []
    }

    function obsCollections() {
        const o = host && host.obs ? host.obs : null
        return o && Array.isArray(o.collections) ? o.collections : []
    }

    function obsProfiles() {
        const o = host && host.obs ? host.obs : null
        return o && Array.isArray(o.profiles) ? o.profiles : []
    }
    function cameraDevicesList() {
        const cs = host && host.cameraService ? host.cameraService : null
        if (!cs || (typeof cs.activeCameras !== "function" && typeof cs.allCameras !== "function")) return []
        const list = typeof cs.activeCameras === "function" ? cs.activeCameras() : cs.allCameras()
        return list.map(c => ({ id: c.id, label: c.label || c.modelName || c.id }))
    }
    function cameraPresetsList(cameraId) {
        const cs = host && host.cameraService ? host.cameraService : null
        if (!cs || typeof cs.allPresetsList !== "function") return []
        return cs.allPresetsList(cameraId || "").map(p => ({
            id: p.id,
            label: p.cameraLabel ? (p.name + " (" + p.cameraLabel + ")") : p.name
        }))
    }

    function obsAllSources() {
        const o = host && host.obs ? host.obs : null
        if (!o) return []
        const seen = Object.create(null)
        const out = []
        if (o.scene_items && typeof o.scene_items === "object") {
            const sceneNames = Object.keys(o.scene_items)
            for (let i = 0; i < sceneNames.length; ++i) {
                const arr = o.scene_items[sceneNames[i]]
                if (!Array.isArray(arr)) continue
                for (let j = 0; j < arr.length; ++j) {
                    const name = arr[j] && arr[j].name ? String(arr[j].name).trim() : ""
                    if (name && !seen[name]) { seen[name] = true; out.push(name) }
                }
            }
        }
        if (Array.isArray(o.inputs)) {
            for (let k = 0; k < o.inputs.length; ++k) {
                const name = String(o.inputs[k] || "").trim()
                if (name && !seen[name]) { seen[name] = true; out.push(name) }
            }
        }
        out.sort((a, b) => a.localeCompare(b))
        return out
    }

    function obsSceneSources(sceneName) {
        const o = host && host.obs ? host.obs : null
        if (!o) return []
        if (!sceneName) return obsAllSources()
        if (!o.scene_items) return []
        const arr = o.scene_items[sceneName]
        return Array.isArray(arr) ? arr.map(it => it && it.name ? String(it.name) : "").filter(s => s.length > 0) : []
    }

    function obsSourceFilters(sourceName) {
        const o = host && host.obs ? host.obs : null
        if (!o || !o.source_filters || !sourceName) return []
        const arr = o.source_filters[sourceName]
        return Array.isArray(arr) ? arr.map(f => f && f.name ? String(f.name) : "").filter(s => s.length > 0) : []
    }

    function obsMacros() {
        const dash = host && typeof host.profileGlobalStore === "function" ? host.profileGlobalStore() : null
        if (!dash || !dash.widgets) return []
        const pageNames = Object.create(null)
        if (dash.pages) {
            for (let p = 0; p < dash.pages.count; ++p) {
                const pg = dash.pages.get(p)
                if (pg && pg.pid) pageNames[String(pg.pid)] = String(pg.name || "")
            }
        }
        const out = []
        let fallbackIdx = 0
        for (let i = 0; i < dash.widgets.count; ++i) {
            const w = dash.widgets.get(i)
            if (!w || w.kind !== "obs_macro") continue
            fallbackIdx += 1
            let steps = []
            try {
                const eff = JSON.parse(ObsMacro.effective(dash, w.wid))
                if (eff && Array.isArray(eff.steps)) steps = eff.steps
            } catch (_) {}
            const rawLabel = String(w.label || "").trim()
            const baseName = rawLabel || ("Macro OBS #" + fallbackIdx)
            const pgName = w.pid && pageNames[String(w.pid)] ? pageNames[String(w.pid)] : ""
            const i18n = host && host.i18n ? host.i18n : null
            const stepTag = i18n && typeof i18n.t === "function"
                ? (steps.length > 1
                    ? i18n.t("streamdeck.macro.stepsPlural", { count: steps.length }, steps.length + " étapes")
                    : i18n.t("streamdeck.macro.stepsSingle", { count: steps.length }, steps.length + " étape"))
                : (steps.length + (steps.length > 1 ? " étapes" : " étape"))
            const detail = pgName ? (pgName + " · " + stepTag) : stepTag
            out.push({ wid: String(w.wid || ""), title: baseName + " (" + detail + ")", label: baseName, steps: steps })
        }
        return out
    }

    function audioNodesList() {
        const h = host
        if (!h || !Array.isArray(h.audioNodes) || typeof h.audioKey !== "function") return []
        const out = []
        const seen = {}
        for (let i = 0; i < h.audioNodes.length; ++i) {
            const n = h.audioNodes[i]
            if (!n || !n.audio) continue
            const k = h.audioKey(n)
            if (seen[k]) continue
            seen[k] = true
            const i18n = h.i18n || null
            const trNode = (k, fb) => (i18n && typeof i18n.t === "function") ? i18n.t(k, null, fb) : fb
            const kindLabel = n.isStream
                ? (n.isSink ? trNode("streamdeck.audio.capture", "Capture") : trNode("streamdeck.audio.app", "App"))
                : (n.isSink ? trNode("streamdeck.audio.output", "Sortie") : trNode("streamdeck.audio.input", "Entrée"))
            out.push({ key: k, label: kindLabel + " · " + (n.description || n.nickname || n.name || k) })
        }
        return out
    }

    function deckPagesList() {
        const dash = host && typeof host.profileGlobalStore === "function" ? host.profileGlobalStore() : null
        if (!dash || !dash.pages) return []
        const out = []
        for (let i = 0; i < dash.pages.count; ++i) {
            const p = dash.pages.get(i)
            if (p) out.push({ pid: String(p.pid || ""), name: String(p.name || p.pid || "Page") })
        }
        return out
    }

    function _slotKey(ctx) {
        if (ctx && ctx.widgetId) return "widget:" + String(ctx.widgetId)
        return (ctx && ctx.serial ? ctx.serial : "") + ":" + (ctx && ctx.pageId ? ctx.pageId : "") + ":" + (ctx && ctx.key !== undefined ? ctx.key : -1)
    }

    // --- M05/M06 Action dispatcher (shared by Stream Deck keys AND Deck plugin_action widgets) ---
    function triggerAction(actionType, params, context) {
        const t = typeof actionType === "string" ? actionType.trim() : ""
        if (!t || t === "none") return false
        const p = params && typeof params === "object" ? params : ({})
        const ctx = context && typeof context === "object" ? context : ({})
        const h = host
        const dash = h && typeof h.profileGlobalStore === "function" ? h.profileGlobalStore() : null

        if (t === "obs_scene") {
            if (h && typeof h.switchObsScene === "function" && p.sceneName)
                return !!h.switchObsScene(String(p.sceneName))
            return false
        }
        if (t === "obs_source_toggle") {
            if (!h || typeof h.setObsSceneItem !== "function" || !p.sceneName || !p.sourceName) return false
            const items = h.obs && h.obs.scene_items && Array.isArray(h.obs.scene_items[p.sceneName])
                ? h.obs.scene_items[p.sceneName] : []
            const found = items.find(it => it && it.name === p.sourceName)
            const nextEnabled = found ? !found.enabled : true
            return !!h.setObsSceneItem(String(p.sceneName), String(p.sourceName), nextEnabled)
        }
        if (t === "obs_filter_toggle") {
            if (h && typeof h.toggleObsSourceFilter === "function" && p.sourceName && p.filterName)
                return !!h.toggleObsSourceFilter(String(p.sourceName), String(p.filterName))
            return false
        }
        if (t === "obs_macro") {
            if (!h || typeof h.runObsMacro !== "function" || !p.macroWid) return false
            const macros = obsMacros()
            const found = macros.find(m => m.wid === p.macroWid)
            if (!found || !found.steps.length) return false
            return !!h.runObsMacro("sd:" + found.wid, found.steps)
        }
        if (t === "audio_mute") {
            if (!h || !Array.isArray(h.audioNodes) || typeof h.audioKey !== "function" || !p.nodeKey) return false
            for (let i = 0; i < h.audioNodes.length; ++i) {
                const n = h.audioNodes[i]
                if (n && n.audio && h.audioKey(n) === p.nodeKey) {
                    n.audio.muted = !n.audio.muted
                    scheduleSyncKeys()
                    return true
                }
            }
            return false
        }
        if (t === "music_play_pause") {
            if (h && h.musicService && typeof h.musicService.togglePlayPause === "function") {
                h.musicService.togglePlayPause()
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "music_next") {
            if (h && h.musicService && typeof h.musicService.playNext === "function") {
                h.musicService.playNext(false)
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "music_prev") {
            if (h && h.musicService && typeof h.musicService.playPrevious === "function") {
                h.musicService.playPrevious()
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "deck_page") {
            if (dash && p.pageId) {
                dash.currentPage = String(p.pageId)
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "deck_prev_page") {
            if (dash && typeof dash.nextPage === "function") {
                dash.nextPage(-1)
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "deck_next_page") {
            if (dash && typeof dash.nextPage === "function") {
                dash.nextPage(1)
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "deck_overview") {
            if (h) {
                h.overviewOpen = !h.overviewOpen
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (t === "deck_studio") {
            if (h) {
                h.studioOpen = !h.studioOpen
                scheduleSyncKeys()
                return true
            }
            return false
        }
        if (ctx.serial && t === "sd_page") {
            return p.targetPageId ? setDevicePage(ctx.serial, String(p.targetPageId), true) : false
        }
        if (ctx.serial && t === "sd_prev_page") {
            const devCfg = config && config.devices ? config.devices[ctx.serial] : null
            return devCfg ? setDevicePage(ctx.serial, SD.stepDevicePage(devCfg, -1), true) : false
        }
        if (ctx.serial && t === "sd_next_page") {
            const devCfg = config && config.devices ? config.devices[ctx.serial] : null
            return devCfg ? setDevicePage(ctx.serial, SD.stepDevicePage(devCfg, 1), true) : false
        }
        if (ctx.serial && t === "sd_home") {
            const devCfg = config && config.devices ? config.devices[ctx.serial] : null
            return devCfg && devCfg.pages.length > 0 ? setDevicePage(ctx.serial, devCfg.pages[0].id, true) : false
        }
        if (ctx.serial && t === "sd_back") {
            const hist = Object.assign({}, _pageHistoryBySerial)
            const stack = Array.isArray(hist[ctx.serial]) ? hist[ctx.serial].slice() : []
            if (stack.length === 0) return false
            const prevPid = stack.pop()
            hist[ctx.serial] = stack
            _pageHistoryBySerial = hist
            return setDevicePage(ctx.serial, prevPid, false)
        }
        if (ctx.serial && t === "sd_folder") {
            const targetPid = p.targetPageId ? String(p.targetPageId) : ""
            if (!targetPid) return false
            if (p.autoBack !== false) {
                const devCfg = config && config.devices ? config.devices[ctx.serial] : null
                const targetPage = devCfg ? devCfg.pages.find(pg => pg.id === targetPid) : null
                if (targetPage && (!targetPage.keys || !targetPage.keys["0"])) {
                    const next = SD.setKeyConfig(config, ctx.serial, targetPid, 0, { actionType: "sd_back" })
                    _commitConfig(next, false)
                }
            }
            return setDevicePage(ctx.serial, targetPid, true)
        }
        if (ctx.serial && t === "sd_page_indicator") {
            const mode = String(p.onPress || "next")
            if (mode === "none") return true
            const devCfg = config && config.devices ? config.devices[ctx.serial] : null
            if (!devCfg || devCfg.pages.length === 0) return false
            if (mode === "home") return setDevicePage(ctx.serial, devCfg.pages[0].id, true)
            return setDevicePage(ctx.serial, SD.stepDevicePage(devCfg, 1), true)
        }
        if (t === "sd_profile") {
            if (!h || !h.profiles || typeof h.profiles.switchProfile !== "function") return false
            const list = profilesList()
            if (list.length === 0) return false
            let targetId = p.profileId ? String(p.profileId) : ""
            if (!targetId) {
                const idx = list.findIndex(pr => pr.id === String(h.profiles.activeId || ""))
                targetId = list[(idx + 1 + list.length) % list.length].id
            }
            if (!targetId) return false
            h.profiles.switchProfile(targetId)
            scheduleSyncKeys()
            return true
        }
        if (ctx.serial && (t === "sd_brightness_up" || t === "sd_brightness_down")) {
            const devCfg = config && config.devices ? config.devices[ctx.serial] : null
            if (!devCfg) return false
            const step = Math.max(1, Math.min(50, Math.round(Number(p.step) || 15)))
            const nextVal = devCfg.brightness + (t === "sd_brightness_up" ? step : -step)
            return setDeviceBrightness(ctx.serial, nextVal)
        }
        if (ctx.serial && t === "sd_brightness_set") {
            const devCfg = config && config.devices ? config.devices[ctx.serial] : null
            if (!devCfg) return false
            return setDeviceBrightness(ctx.serial, SD.nextBrightnessLevel(devCfg.brightness, p))
        }
        if (t === "sd_sleep") {
            if (p.allDevices === true || !ctx.serial) {
                if (_allDevicesSleeping()) {
                    _wakeAllSleeping()
                    return true
                }
                const serials = _allKnownSerials()
                const sl = Object.assign({}, _sleepingBySerial)
                for (let i = 0; i < serials.length; ++i) {
                    const s = serials[i]
                    sl[s] = true
                    _sendWorker({ type: "set_brightness", serial: s, brightness: 0 })
                    _sendWorker({ type: "clear", serial: s })
                }
                _sleepingBySerial = sl
                _groupedWake = true
                liveRevision += 1
                return serials.length > 0
            }
            if (!ctx.serial) return false
            const sl = Object.assign({}, _sleepingBySerial)
            sl[ctx.serial] = true
            _sleepingBySerial = sl
            _groupedWake = false
            _sendWorker({ type: "set_brightness", serial: ctx.serial, brightness: 0 })
            _sendWorker({ type: "clear", serial: ctx.serial })
            liveRevision += 1
            return true
        }
        if (t === "sd_separator" || t === "sd_clock") {
            return true
        }
        if (t === "sd_weather") {
            const ws = h && h.weatherService ? h.weatherService : null
            if (!ws || typeof ws.fetchWeather !== "function") return false
            const lat = Number.isFinite(Number(p.lat)) ? Number(p.lat) : 48.8566
            const lon = Number.isFinite(Number(p.lon)) ? Number(p.lon) : 2.3522
            const units = p.units === "imperial" ? "imperial" : "metric"
            ws.fetchWeather(lat, lon, units, 15, true)
            scheduleSyncKeys()
            return true
        }
        if (t === "sd_timer") {
            const slotKey = _slotKey(ctx)
            const defSec = Math.max(1, Math.round(Number(p.durationSec) || 60))
            const map = Object.assign({}, _timersByKey)
            const cur = map[slotKey]
            if (!cur || cur.done) {
                map[slotKey] = { remaining: defSec, duration: defSec, running: true, done: false, lastTickMs: Date.now() }
            } else if (cur.running) {
                map[slotKey] = Object.assign({}, cur, { running: false })
            } else {
                map[slotKey] = Object.assign({}, cur, { running: true, lastTickMs: Date.now() })
            }
            _timersByKey = map
            scheduleSyncKeys()
            return true
        }
        if (t === "macro_run") {
            const m = MacroReg.findMacro(macrosConfig, p.macroId)
            if (!m || !Array.isArray(m.steps) || m.steps.length === 0) return false
            if (_runningMacroId === m.id) {
                _cancelRunningMacro()
                return true
            }
            _enqueueMultiSteps(m.steps, ctx, m.id)
            return true
        }
        if (t === "macro_switch") {
            const m = MacroReg.findMacro(macrosConfig, p.macroId)
            if (!m) return false
            const slotKey = _slotKey(ctx)
            const map = Object.assign({}, _switchStateByKey)
            const nextB = !map[slotKey]
            map[slotKey] = nextB
            _switchStateByKey = map
            const steps = nextB ? m.stepsB : m.steps
            _runningMacroStateB = nextB
            if (Array.isArray(steps) && steps.length > 0) _enqueueMultiSteps(steps, ctx, m.id)
            scheduleSyncKeys()
            return true
        }
        if (t === "macro_delay") {
            return true
        }
        if (t === "obs_source_pulse") {
            if (!h || typeof h.runObsMacro !== "function" || !p.sceneName || !p.sourceName) return false
            const ms = MacroReg.clampDelayMs(p.ms, 2000)
            return !!h.runObsMacro("pulse:" + Date.now(), [{ type: "source_pulse", scene: String(p.sceneName), source: String(p.sourceName), ms: ms }])
        }
        if (t === "sd_multi_action") {
            const steps = SD.parseMultiSteps(p.stepsJson)
            if (steps.length === 0) return false
            _enqueueMultiSteps(steps, ctx)
            return true
        }
        if (t === "sd_multi_switch") {
            const slotKey = _slotKey(ctx)
            const map = Object.assign({}, _switchStateByKey)
            const nextB = !map[slotKey]
            map[slotKey] = nextB
            _switchStateByKey = map
            const steps = SD.parseMultiSteps(nextB ? p.stepsBJson : p.stepsAJson)
            if (steps.length > 0) _enqueueMultiSteps(steps, ctx)
            scheduleSyncKeys()
            return true
        }
        if (t === "sys_hotkey") {
            return _enqueueSysAction("hotkey", { keys: String(p.keys || "") })
        }
        if (t === "sys_hotkey_switch") {
            const slotKey = _slotKey(ctx)
            const map = Object.assign({}, _switchStateByKey)
            const nextB = !map[slotKey]
            map[slotKey] = nextB
            _switchStateByKey = map
            scheduleSyncKeys()
            return _enqueueSysAction("hotkey", { keys: String(nextB ? (p.keysB || "") : (p.keysA || "")) })
        }
        if (t === "sys_text") {
            return _enqueueSysAction("text", { text: String(p.text || ""), pressEnter: !!p.pressEnter })
        }
        if (t === "sys_open") {
            return _enqueueSysAction("open", { target: String(p.target || "") })
        }
        if (t === "sys_url") {
            return _enqueueSysAction("url", { url: String(p.url || "") })
        }
        if (t === "sys_command") {
            return _enqueueSysAction("command", { command: String(p.command || "") })
        }
        // M07 plugin action dispatch (M05 bounded service commands or M06 Python handler)
        const def = SD.findActionDef(t, pluginActions)
        if (def && def.isPlugin) {
            const cmd = def.serviceCommand || ""
            if (cmd === "obs.switch_scene" && h && typeof h.switchObsScene === "function" && p.sceneName)
                return !!h.switchObsScene(String(p.sceneName))
            if (cmd === "obs.show_source" && h && typeof h.setObsSceneItem === "function" && p.sceneName && p.sourceName)
                return !!h.setObsSceneItem(String(p.sceneName), String(p.sourceName), true)
            if (cmd === "obs.hide_source" && h && typeof h.setObsSceneItem === "function" && p.sceneName && p.sourceName)
                return !!h.setObsSceneItem(String(p.sceneName), String(p.sourceName), false)
            if (cmd === "obs.enable_filter" && h && typeof h.setObsSourceFilter === "function" && p.sourceName && p.filterName)
                return !!h.setObsSourceFilter(String(p.sourceName), String(p.filterName), true)
            if (cmd === "obs.disable_filter" && h && typeof h.setObsSourceFilter === "function" && p.sourceName && p.filterName)
                return !!h.setObsSourceFilter(String(p.sourceName), String(p.filterName), false)
            if (cmd === "obs.reconnect" && h && typeof h.reconnectObs === "function")
                return !!h.reconnectObs()
            if (cmd.indexOf("obs.") === 0 && h && typeof h.sendObsAction === "function") {
                const actionName = cmd.slice(4)
                return !!h.sendObsAction(actionName, p)
            }
            if (cmd.indexOf("camera.") === 0 && h && h.cameraService && typeof h.cameraService.executeCommand === "function") {
                return !!h.cameraService.executeCommand(cmd, p)
            }
            if (def.handler) {
                pluginActionRunner.scriptPath = def.handler.indexOf("/") === 0 ? def.handler : (Quickshell.shellDir + "/" + def.handler)
                pluginActionRunner.payload = JSON.stringify({
                    type: "trigger",
                    actionId: def.id,
                    params: p,
                    key: ctx.key !== undefined ? ctx.key : -1,
                    serial: ctx.serial || ""
                }) + "\n"
                pluginActionRunner.running = false
                pluginActionRunner.running = true
                return true
            }
        }
        return false
    }

    function _cancelRunningMacro() {
        const had = _runningMacroId !== "" || _multiQueue.length > 0 || _activeRunId !== ""
        if ((coreDaemonReady || macroWorkerReady) && _activeRunId) {
            _sendMacroRpc({ cmd: "cancel", runId: _activeRunId })
        }
        multiActionTimer.stop()
        _multiQueue = []
        _activeRunId = ""
        _activeRunCtx = ({})
        _runningMacroId = ""
        _runningMacroStep = 0
        _runningMacroOrigIndex = -1
        _runningMacroTotal = 0
        _runningMacroWaitUntilMs = 0
        _runningMacroStateB = false
        liveRevision += 1
        scheduleSyncKeys()
        return had
    }

    function _enqueueMultiSteps(steps, ctx, macroId) {
        const mid = macroId ? String(macroId) : ""
        if ((coreDaemonReady || macroWorkerReady) && mid && !lab) {
            const runId = "run-" + Date.now() + "-" + _macroRpcNextId
            _activeRunId = runId
            _activeRunCtx = ctx || ({})
            _runningMacroId = mid
            _runningMacroStep = 0
            _runningMacroOrigIndex = -1
            _runningMacroTotal = MacroReg.activeStepsCount(steps)
            _runningMacroWaitUntilMs = 0
            liveRevision += 1
            _sendMacroRpc({ cmd: "run", runId: runId, macroId: mid, steps: steps }, function(resp) {
                if (!resp || !resp.ok) {
                    if (_activeRunId === runId) _cancelRunningMacro()
                }
            })
            return
        }
        const activeItems = []
        for (let i = 0; i < steps.length; ++i) {
            if (steps[i] && steps[i].enabled !== false)
                activeItems.push({ step: steps[i], origIndex: i })
        }
        const q = _multiQueue.slice()
        for (let j = 0; j < activeItems.length; ++j)
            q.push({ step: activeItems[j].step, origIndex: activeItems[j].origIndex, ctx: ctx, macroId: mid, stepIndex: j + 1, totalSteps: activeItems.length })
        _multiQueue = q
        if (!multiActionTimer.running) _drainMultiQueue()
    }

    function _drainMultiQueue() {
        _runningMacroWaitUntilMs = 0
        while (_multiQueue.length > 0) {
            const q = _multiQueue.slice()
            const item = q.shift()
            _multiQueue = q
            if (item && item.step) {
                if (item.macroId) {
                    _runningMacroId = item.macroId
                    _runningMacroStep = item.stepIndex || 1
                    _runningMacroOrigIndex = item.origIndex !== undefined ? item.origIndex : -1
                    _runningMacroTotal = item.totalSteps || 1
                    liveRevision += 1
                }
                if (item.step.actionType === "macro_delay") {
                    const waitMs = MacroReg.clampDelayMs(item.step.params && item.step.params.ms, 1000)
                    if (_multiQueue.length > 0) {
                        _runningMacroWaitUntilMs = Date.now() + waitMs
                        liveRevision += 1
                        scheduleSyncKeys()
                        multiActionTimer.interval = waitMs
                        multiActionTimer.restart()
                        return
                    }
                    continue
                }
                triggerAction(item.step.actionType, item.step.params, item.ctx)
                if (item.step.delayMs > 0 && _multiQueue.length > 0) {
                    _runningMacroWaitUntilMs = Date.now() + item.step.delayMs
                    liveRevision += 1
                    scheduleSyncKeys()
                    multiActionTimer.interval = item.step.delayMs
                    multiActionTimer.restart()
                    return
                }
            }
        }
        if (_runningMacroId) {
            _runningMacroId = ""
            _runningMacroStep = 0
            _runningMacroOrigIndex = -1
            _runningMacroTotal = 0
            _runningMacroWaitUntilMs = 0
            _runningMacroStateB = false
            liveRevision += 1
            scheduleSyncKeys()
        }
    }

    function _handleMacroWorkerLine(line) {
        if (!line || !line.trim()) return
        let msg = null
        try { msg = JSON.parse(line) } catch (_) { return }
        if (!msg || typeof msg !== "object") return
        if (msg.event) {
            if (msg.runId && _activeRunId && msg.runId !== _activeRunId) return
            if (msg.event === "macro_started") {
                _runningMacroId = String(msg.macroId || _runningMacroId)
                _runningMacroTotal = Number(msg.totalSteps) || 0
                _runningMacroStep = 0
                _runningMacroOrigIndex = -1
                _runningMacroWaitUntilMs = 0
                liveRevision += 1
                scheduleSyncKeys()
            } else if (msg.event === "macro_step") {
                _runningMacroId = String(msg.macroId || _runningMacroId)
                _runningMacroStep = Number(msg.stepIndex) || 1
                _runningMacroOrigIndex = msg.origIndex !== undefined ? Number(msg.origIndex) : -1
                _runningMacroTotal = Number(msg.totalSteps) || _runningMacroTotal
                _runningMacroWaitUntilMs = 0
                liveRevision += 1
                triggerAction(String(msg.actionType || ""), msg.params || ({}), _activeRunCtx)
            } else if (msg.event === "macro_wait") {
                _runningMacroId = String(msg.macroId || _runningMacroId)
                _runningMacroStep = Number(msg.stepIndex) || 1
                _runningMacroOrigIndex = msg.origIndex !== undefined ? Number(msg.origIndex) : -1
                _runningMacroTotal = Number(msg.totalSteps) || _runningMacroTotal
                _runningMacroWaitUntilMs = Date.now() + (Number(msg.waitMs) || 0)
                liveRevision += 1
                scheduleSyncKeys()
            } else if (msg.event === "macro_done") {
                _activeRunId = ""
                _activeRunCtx = ({})
                _runningMacroId = ""
                _runningMacroStep = 0
                _runningMacroOrigIndex = -1
                _runningMacroTotal = 0
                _runningMacroWaitUntilMs = 0
                _runningMacroStateB = false
                liveRevision += 1
                scheduleSyncKeys()
            }
            return
        }
        const id = msg.id
        if (id !== undefined && _macroRpcPending[id]) {
            const cb = _macroRpcPending[id]
            const next = Object.assign({}, _macroRpcPending)
            delete next[id]
            _macroRpcPending = next
            try { cb(msg) } catch (_) {}
        }
    }

    function _enqueueSysAction(kind, params) {
        if (lab) return false
        const payloadParams = Object.assign({}, params || {})
        if ((kind === "command" || kind === "shell" || kind === "open" || kind === "url") && host) {
            if (typeof host.fullscreenDeckOutputs === "function") {
                const avoid = host.fullscreenDeckOutputs()
                if (Array.isArray(avoid) && avoid.length > 0) payloadParams.avoidOutputs = avoid
            }
            if (typeof host.preferredLaunchOutput === "function") {
                const fb = host.preferredLaunchOutput()
                if (fb) payloadParams.fallbackOutput = fb
            }
        }
        const q = _sysQueue.slice()
        q.push({ kind: kind, params: payloadParams })
        _sysQueue = q
        if (!sysActionRunner.running) _drainSysQueue()
        return true
    }

    function _drainSysQueue() {
        if (sysActionRunner.running || _sysQueue.length === 0) return
        const q = _sysQueue.slice()
        const next = q.shift()
        _sysQueue = q
        if (coreDaemonReady && host && host.coreDaemon && typeof host.coreDaemon.rpcCall === "function") {
            host.coreDaemon.rpcCall("sd.sys.exec", next, function(resp) {
                if (resp && resp.ok === false) {
                    console.warn("[EdgeDeck StreamDeck] sd.sys.exec failed:", next.kind, resp.error || "")
                }
                Qt.callLater(() => runtime._drainSysQueue())
            })
            return
        }
        sysActionRunner.payload = JSON.stringify(next) + "\n"
        sysActionRunner.running = true
    }

    function _tickTimers() {
        const keys = Object.keys(_timersByKey)
        if (keys.length === 0) return
        const now = Date.now()
        let changed = false
        const map = Object.assign({}, _timersByKey)
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i]
            const t = map[k]
            if (!t || !t.running || t.done) continue
            const elapsed = Math.floor((now - t.lastTickMs) / 1000)
            if (elapsed <= 0) continue
            const rem = Math.max(0, t.remaining - elapsed)
            map[k] = {
                remaining: rem,
                duration: t.duration,
                running: rem > 0,
                done: rem === 0,
                lastTickMs: t.lastTickMs + elapsed * 1000
            }
            changed = true
        }
        if (changed) _timersByKey = map
    }

    function triggerKey(serial, keyIndex) {
        const devCfg = config && config.devices ? config.devices[serial] : null
        if (!devCfg || devCfg.enabled === false) return false
        if (_wakeIfSleeping(serial)) return true
        const keyCfg = SD.getKeyConfig(devCfg, devCfg.activePageId, keyIndex)
        if (!keyCfg || keyCfg.actionType === "none") return false
        return triggerAction(keyCfg.actionType, keyCfg.params, { serial: serial, pageId: devCfg.activePageId, key: keyIndex })
    }

    function _allKnownSerials() {
        const seen = {}
        const out = []
        const phys = Array.isArray(physicalDevices) ? physicalDevices : []
        for (let i = 0; i < phys.length; ++i) {
            if (phys[i] && phys[i].serial && phys[i].supported !== false && !seen[phys[i].serial]) {
                seen[phys[i].serial] = true
                out.push(phys[i].serial)
            }
        }
        const cfgDevs = config && config.devices ? config.devices : {}
        const keys = Object.keys(cfgDevs)
        for (let j = 0; j < keys.length; ++j) {
            if (keys[j] && !seen[keys[j]]) {
                seen[keys[j]] = true
                out.push(keys[j])
            }
        }
        return out
    }

    function _allDevicesSleeping() {
        const serials = _allKnownSerials()
        if (serials.length === 0) return false
        for (let i = 0; i < serials.length; ++i) {
            if (!_sleepingBySerial[serials[i]]) return false
        }
        return true
    }

    function _wakeAllSleeping() {
        const sleeping = Object.keys(_sleepingBySerial)
        _sleepingBySerial = ({})
        _groupedWake = false
        for (let i = 0; i < sleeping.length; ++i) {
            const s = sleeping[i]
            const devCfg = config && config.devices ? config.devices[s] : null
            if (devCfg) _sendWorker({ type: "set_brightness", serial: s, brightness: devCfg.brightness })
        }
        scheduleSyncKeys()
    }

    function _wakeIfSleeping(serial) {
        if (!_sleepingBySerial[serial]) return false
        if (_groupedWake) {
            _wakeAllSleeping()
            return true
        }
        const devCfg = config && config.devices ? config.devices[serial] : null
        const sl = Object.assign({}, _sleepingBySerial)
        delete sl[serial]
        _sleepingBySerial = sl
        if (devCfg) _sendWorker({ type: "set_brightness", serial: serial, brightness: devCfg.brightness })
        scheduleSyncKeys()
        return true
    }

    function triggerDialTurn(serial, dialIndex, delta) {
        const devCfg = config && config.devices ? config.devices[serial] : null
        if (!devCfg || devCfg.enabled === false || dialIndex < 0 || dialIndex > 3 || !delta) return false
        if (_wakeIfSleeping(serial)) return true
        const dialCfg = SD.getDialConfig(devCfg, devCfg.activePageId, dialIndex)
        if (!dialCfg || dialCfg.actionType === "none") return false
        const t = dialCfg.actionType
        const p = dialCfg.params || {}
        const h = host
        const dir = delta > 0 ? 1 : -1

        if (t === "audio_volume") {
            if (!h || !Array.isArray(h.audioNodes) || typeof h.audioKey !== "function" || !p.nodeKey) return false
            const stepPct = Math.max(1, Math.min(25, Math.round(Number(p.step) || 5)))
            for (let i = 0; i < h.audioNodes.length; ++i) {
                const n = h.audioNodes[i]
                if (n && n.audio && h.audioKey(n) === p.nodeKey) {
                    const cur = Number.isFinite(n.audio.volume) ? n.audio.volume : 0
                    n.audio.volume = Math.max(0, Math.min(1.5, Math.round((cur + (delta * stepPct) / 100) * 100) / 100))
                    _syncTouchstripNow(serial)
                    return true
                }
            }
            return false
        }
        if (t === "obs_input_volume") {
            if (!h || typeof h.sendObsAction !== "function" || !p.inputName) return false
            const stepDb = Math.max(1, Math.min(12, Math.round(Number(p.step) || 2)))
            return !!h.sendObsAction("set_input_volume", { inputName: String(p.inputName), mode: "delta", volumeDb: delta * stepDb })
        }
        if (t === "sd_brightness") {
            const step = Math.max(1, Math.min(25, Math.round(Number(p.step) || 5)))
            return setDeviceBrightness(serial, devCfg.brightness + delta * step)
        }
        if (t === "sd_page_step") {
            return setDevicePage(serial, SD.stepDevicePage(devCfg, dir), true)
        }
        if (t === "deck_page_step") {
            return triggerAction(dir > 0 ? "deck_next_page" : "deck_prev_page", {}, { serial: serial })
        }
        if (t === "music_volume_track") {
            return triggerAction(dir > 0 ? "music_next" : "music_prev", {}, { serial: serial })
        }
        if (t === "camera_pan" || t === "camera_tilt" || t === "camera_zoom") {
            const cs = h && h.cameraService ? h.cameraService : null
            if (!cs || typeof cs.stepPtz !== "function") return false
            const axis = t.slice(7)
            return !!cs.stepPtz(String(p.cameraId || ""), axis, delta, p.step)
        }
        return false
    }

    function triggerDialPress(serial, dialIndex) {
        const devCfg = config && config.devices ? config.devices[serial] : null
        if (!devCfg || devCfg.enabled === false || dialIndex < 0 || dialIndex > 3) return false
        if (_wakeIfSleeping(serial)) return true
        const dialCfg = SD.getDialConfig(devCfg, devCfg.activePageId, dialIndex)
        if (!dialCfg || dialCfg.actionType === "none") return false
        const t = dialCfg.actionType
        const p = dialCfg.params || {}
        if (t === "audio_volume") return triggerAction("audio_mute", { nodeKey: p.nodeKey }, { serial: serial })
        if (t === "obs_input_volume") return host && typeof host.sendObsAction === "function" && p.inputName
            ? !!host.sendObsAction("toggle_input_mute", { inputName: String(p.inputName) }) : false
        if (t === "sd_brightness") return triggerAction("sd_sleep", {}, { serial: serial })
        if (t === "sd_page_step") return triggerAction("sd_home", {}, { serial: serial })
        if (t === "deck_page_step") return triggerAction("deck_overview", {}, { serial: serial })
        if (t === "music_volume_track") return triggerAction("music_play_pause", {}, { serial: serial })
        if (t === "camera_pan" || t === "camera_tilt" || t === "camera_zoom") {
            const cs = host && host.cameraService ? host.cameraService : null
            if (!cs) return false
            const pressMode = String(p.pressAction || "center")
            if (pressMode === "tracking") return !!cs.toggleTracking(String(p.cameraId || ""))
            return !!cs.centerPtz(String(p.cameraId || ""))
        }
        return false
    }

    function handleTouchEvent(serial, msg) {
        if (!serial || !msg) return false
        const devCfg = config && config.devices ? config.devices[serial] : null
        if (!devCfg || devCfg.enabled === false) return false
        if (_wakeIfSleeping(serial)) return true
        if (msg.event === "swipe" && msg.delta) {
            return triggerAction(msg.delta > 0 ? "sd_next_page" : "sd_prev_page", {}, { serial: serial })
        }
        if ((msg.event === "tap" || msg.event === "long") && Number.isInteger(msg.slot)) {
            return triggerDialPress(serial, msg.slot)
        }
        return false
    }

    function _sendWorker(obj) {
        if (useNativeHid && obj && typeof obj === "object") {
            const t = String(obj.type || "")
            const ser = String(obj.serial || "")
            if (t === "set_brightness" && typeof Quickshell.setStreamDeckBrightness === "function") {
                return Quickshell.setStreamDeckBrightness(ser, Number(obj.brightness) || 0)
            }
            if (t === "blank" && typeof Quickshell.blankStreamDeck === "function") {
                return Quickshell.blankStreamDeck(ser)
            }
            if ((t === "reset" || t === "clear") && typeof Quickshell.resetStreamDeck === "function") {
                return Quickshell.resetStreamDeck(ser)
            }
            if (t === "set_keys" && Array.isArray(obj.keys) && typeof Quickshell.setStreamDeckKeySpec === "function") {
                for (let i = 0; i < obj.keys.length; ++i) {
                    const entry = obj.keys[i]
                    if (entry && entry.spec) Quickshell.setStreamDeckKeySpec(ser, Number(entry.key), entry.spec)
                }
                return true
            }
            if (t === "set_touchstrip" && Array.isArray(obj.slots) && typeof Quickshell.setStreamDeckTouchstripSpecs === "function") {
                return Quickshell.setStreamDeckTouchstripSpecs(ser, obj.slots)
            }
            return true
        }
        if (!worker.running) return false
        try {
            if (obj && obj.type === "blank" && obj.serial) {
                worker.write(JSON.stringify({ type: "clear", serial: obj.serial }) + "\n")
                worker.write(JSON.stringify({ type: "set_brightness", serial: obj.serial, brightness: 0 }) + "\n")
                return true
            }
            worker.write(JSON.stringify(obj) + "\n")
            return true
        } catch (_) {
            return false
        }
    }

    function _syncTouchstripNow(serial) {
        if (!serial) return
        const devCfg = config && config.devices ? config.devices[serial] : null
        if (!devCfg || devCfg.enabled === false || _sleepingBySerial[serial]) return
        const dialCount = SD.modelInfo(devCfg.model).dials || 0
        if (dialCount <= 0) return
        const i18n = host ? host.i18n : null
        const live = liveStateSnapshot(serial)
        const stripSlots = []
        for (let d = 0; d < dialCount; ++d) {
            const dialCfg = SD.getDialConfig(devCfg, devCfg.activePageId, d)
            stripSlots.push(SD.resolveDialVisual(dialCfg, live, null, i18n))
        }
        _sendWorker({ type: "set_touchstrip", serial: serial, slots: stripSlots })
    }

    function scheduleSyncKeys() {
        liveRevision += 1
        syncTimer.restart()
    }

    function syncPhysicalDevices() {
        if ((!useNativeHid && !worker.running) || !Array.isArray(physicalDevices) || physicalDevices.length === 0) return
        const i18n = host ? host.i18n : null
        for (let i = 0; i < physicalDevices.length; ++i) {
            const p = physicalDevices[i]
            if (!p || !p.serial || p.supported === false) continue
            const devCfg = config.devices && config.devices[p.serial] ? config.devices[p.serial] : null
            if (!devCfg || devCfg.enabled === false || _sleepingBySerial[p.serial]) continue
            const live = liveStateSnapshot(p.serial)
            const batch = []
            const totalKeys = p.keys || SD.modelInfo(devCfg.model).keys
            for (let k = 0; k < totalKeys; ++k) {
                const keyCfg = SD.getKeyConfig(devCfg, devCfg.activePageId, k)
                const slotKey = p.serial + ":" + devCfg.activePageId + ":" + k
                const vis = SD.resolveKeyVisual(keyCfg, live, null, i18n, pluginActions, slotKey)
                batch.push({ key: k, spec: vis })
            }
            _sendWorker({ type: "set_keys", serial: p.serial, keys: batch })
            const dialCount = p.dials || SD.modelInfo(devCfg.model).dials || 0
            if (dialCount > 0) {
                const stripSlots = []
                for (let d = 0; d < dialCount; ++d) {
                    const dialCfg = SD.getDialConfig(devCfg, devCfg.activePageId, d)
                    stripSlots.push(SD.resolveDialVisual(dialCfg, live, null, i18n))
                }
                _sendWorker({ type: "set_touchstrip", serial: p.serial, slots: stripSlots })
            }
        }
    }

    readonly property bool pickingImage: imagePickerProc.running

    function pickImageForKey(serial, pageId, keyIndex, fieldName, currentPath) {
        if (!serial || !pageId || keyIndex < 0 || imagePickerProc.running) return false
        const allowed = ["iconPath", "activeIconPath", "bgImagePath", "activeBgImagePath"]
        if (allowed.indexOf(fieldName) < 0) return false
        imagePickerProc.customCallback = null
        imagePickerProc.targetSerial = serial
        imagePickerProc.targetPageId = pageId
        imagePickerProc.targetKeyIndex = keyIndex
        imagePickerProc.targetField = fieldName
        return _startImagePicker(currentPath)
    }

    function pickImageWithCallback(currentPath, callback) {
        if (typeof callback !== "function" || imagePickerProc.running) return false
        imagePickerProc.targetSerial = ""
        imagePickerProc.targetPageId = ""
        imagePickerProc.targetKeyIndex = -1
        imagePickerProc.targetField = ""
        imagePickerProc.customCallback = callback
        return _startImagePicker(currentPath)
    }

    function _applyPickedImagePath(pickedPath) {
        if (!pickedPath) return
        if (typeof imagePickerProc.customCallback === "function") {
            const cb = imagePickerProc.customCallback
            imagePickerProc.customCallback = null
            cb(pickedPath)
            return
        }
        const dev = runtime.config && runtime.config.devices ? runtime.config.devices[imagePickerProc.targetSerial] : null
        if (dev) {
            const existing = SD.getKeyConfig(dev, imagePickerProc.targetPageId, imagePickerProc.targetKeyIndex)
            const merged = Object.assign({}, existing)
            merged[imagePickerProc.targetField] = pickedPath
            runtime.setKey(imagePickerProc.targetSerial, imagePickerProc.targetPageId, imagePickerProc.targetKeyIndex, merged)
        }
    }

    function _startImagePicker(currentPath) {
        const cur = typeof currentPath === "string" ? currentPath : ""
        const slash = cur.startsWith("/") ? cur.lastIndexOf("/") : -1
        const startDir = slash > 0 ? cur.slice(0, slash) : ""
        const fb = (runtime.host && runtime.host.fileBrowser) ? runtime.host.fileBrowser : null
        if (fb && typeof fb.open === "function") {
            const i18n = (runtime.host && runtime.host.i18n && typeof runtime.host.i18n.t === "function") ? runtime.host.i18n : null
            const titleStr = i18n ? i18n.t("streamdeck.pickImageTitle", null, "Choisir une image ou icône") : "Choisir une image ou icône"
            fb.open({
                target: "studio",
                mode: "file",
                title: titleStr,
                startDir: startDir,
                extensions: [".png", ".jpg", ".jpeg", ".webp", ".svg"],
                thumbnails: true,
                contextKey: "streamdeck_image"
            }, function(paths) {
                if (Array.isArray(paths) && paths.length > 0 && paths[0])
                    runtime._applyPickedImagePath(paths[0])
            }, function() {
                imagePickerProc.customCallback = null
            })
            return true
        }
        const script = Quickshell.shellDir + "/backend/pick_image.py"
        imagePickerProc.command = startDir
            ? ["python3", script, "--allow-svg", startDir]
            : ["python3", script, "--allow-svg"]
        imagePickerProc.running = true
        return true
    }

    Process {
        id: imagePickerProc
        property string targetSerial: ""
        property string targetPageId: ""
        property int targetKeyIndex: -1
        property string targetField: ""
        property var customCallback: null
        command: ["python3", Quickshell.shellDir + "/backend/pick_image.py", "--allow-svg"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text)
                    if (res && res.ok && typeof res.path === "string" && res.path.length > 0) {
                        if (typeof imagePickerProc.customCallback === "function") {
                            const cb = imagePickerProc.customCallback
                            imagePickerProc.customCallback = null
                            cb(res.path)
                            return
                        }
                        const dev = runtime.config && runtime.config.devices ? runtime.config.devices[imagePickerProc.targetSerial] : null
                        if (dev) {
                            const existing = SD.getKeyConfig(dev, imagePickerProc.targetPageId, imagePickerProc.targetKeyIndex)
                            const merged = Object.assign({}, existing)
                            merged[imagePickerProc.targetField] = res.path
                            runtime.setKey(imagePickerProc.targetSerial, imagePickerProc.targetPageId, imagePickerProc.targetKeyIndex, merged)
                        }
                    }
                } catch (e) {}
                imagePickerProc.customCallback = null
            }
        }
    }

    function searchDeviceArtwork(query, callback) {
        if (!query || typeof callback !== "function" || artworkSearchProc.running) return false
        artworkSearchProc.callback = callback
        artworkSearchProc.command = ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "search", "--query", String(query), "--limit", "8"]
        artworkSearchProc.running = true
        return true
    }

    function downloadDeviceArtwork(deviceKey, url, callback, removeBg) {
        if (!deviceKey || !url || artworkActionProc.running) return false
        artworkActionProc.callback = typeof callback === "function" ? callback : null
        const cmd = ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "download", "--device", String(deviceKey), "--url", String(url)]
        if (removeBg !== false) cmd.push("--remove-bg")
        artworkActionProc.command = cmd
        artworkActionProc.running = true
        return true
    }

    function setDeviceArtworkFile(deviceKey, filePath, callback, removeBg) {
        if (!deviceKey || !filePath || artworkActionProc.running) return false
        artworkActionProc.callback = typeof callback === "function" ? callback : null
        const cmd = ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "set-file", "--device", String(deviceKey), "--path", String(filePath)]
        if (removeBg !== false) cmd.push("--remove-bg")
        artworkActionProc.command = cmd
        artworkActionProc.running = true
        return true
    }

    function clearDeviceArtwork(deviceKey, callback) {
        if (!deviceKey || artworkActionProc.running) return false
        artworkActionProc.callback = typeof callback === "function" ? callback : null
        artworkActionProc.command = ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "clear", "--device", String(deviceKey)]
        artworkActionProc.running = true
        return true
    }

    Process {
        id: artworkListProc
        command: ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const msg = JSON.parse(text)
                    if (msg && msg.ok && msg.artworks && typeof msg.artworks === "object") {
                        runtime.deviceArtworks = msg.artworks
                        runtime.deviceArtworksRevision += 1
                    }
                } catch (_) {}
            }
        }
    }

    Process {
        id: artworkSearchProc
        property var callback: null
        command: ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "search", "--query", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const cb = artworkSearchProc.callback
                artworkSearchProc.callback = null
                if (typeof cb !== "function") return
                try {
                    const msg = JSON.parse(text)
                    if (msg && msg.ok) cb(true, Array.isArray(msg.results) ? msg.results : [], "")
                    else cb(false, [], msg && msg.error ? String(msg.error) : "search_failed")
                } catch (e) {
                    cb(false, [], "parse_error")
                }
            }
        }
    }

    Process {
        id: artworkActionProc
        property var callback: null
        command: ["python3", "-B", Quickshell.shellDir + "/backend/device_artwork.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cb = artworkActionProc.callback
                artworkActionProc.callback = null
                let ok = false
                let err = ""
                try {
                    const msg = JSON.parse(text)
                    if (msg && msg.ok) {
                        ok = true
                        if (msg.artworks && typeof msg.artworks === "object") {
                            runtime.deviceArtworks = msg.artworks
                            runtime.deviceArtworksRevision += 1
                        }
                    } else {
                        err = msg && msg.error ? String(msg.error) : "action_failed"
                    }
                } catch (e) {
                    err = "parse_error"
                }
                if (typeof cb === "function") cb(ok, err)
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 250
        repeat: false
        onTriggered: runtime._runSave()
    }

    Timer {
        id: macrosSaveTimer
        interval: 250
        repeat: false
        onTriggered: runtime._runSaveMacros()
    }

    Connections {
        target: (runtime.host && runtime.host.coreDaemon) ? runtime.host.coreDaemon : null
        function onCoreEvent(eventName, data) {
            if (!eventName || eventName.indexOf("macro.") !== 0 || !data) return
            const mapped = eventName.replace("macro.", "macro_")
            runtime._handleMacroWorkerLine(JSON.stringify(Object.assign({ event: mapped }, data)))
        }
    }

    // Persistent native Tenor macro worker (core/bin/macro_worker) with fallback
    Process {
        id: macroWorker
        command: [runtime.macroWorkerBinary]
        stdinEnabled: true
        onRunningChanged: {
            if (running) runtime._flushMacroRpcQueue()
            else runtime.macroWorkerReady = false
        }
        stdout: SplitParser {
            onRead: line => runtime._handleMacroWorkerLine(line)
        }
        onExited: (code, status) => {
            runtime.macroWorkerReady = false
            if (code !== 0 && !runtime._macroAutoBuildAttempted && !runtime.lab) {
                runtime._macroAutoBuildAttempted = true
                runtime.macroWorkerBuilding = true
                macroWorkerBuilder.running = true
            }
        }
    }

    Process {
        id: macroWorkerBuilder
        command: ["bash", runtime.macroBuildScript]
        onExited: (code, status) => {
            runtime.macroWorkerBuilding = false
            if (code === 0) runtime._ensureMacroWorker()
        }
    }

    // Fallback one-shot profile macros loader / saver (profiles/<id>/macros.json)
    Process {
        id: macrosLoader
        command: ["python3", "-B", Quickshell.shellDir + "/modules/streamdeck/streamdeck_config.py", "load-macros"]
        property string lastLine: ""
        function _consume(line) {
            if (!line || !line.trim()) return
            try {
                const msg = JSON.parse(line)
                if (msg && msg.ok && msg.macros) {
                    runtime.macrosConfig = MacroReg.normalizeStore(msg.macros)
                    runtime.macrosLoaded = true
                    runtime.macrosRevision += 1
                    runtime.scheduleSyncKeys()
                }
            } catch (_) {}
        }
        stdout: SplitParser {
            onRead: line => { macrosLoader.lastLine = line; macrosLoader._consume(line) }
        }
        onExited: (code, status) => {
            Qt.callLater(() => {
                if (!runtime.macrosLoaded && macrosLoader.lastLine) macrosLoader._consume(macrosLoader.lastLine)
                macrosLoader.lastLine = ""
            })
        }
    }

    Process {
        id: macrosSaver
        property string payload: ""
        command: ["python3", "-B", Quickshell.shellDir + "/modules/streamdeck/streamdeck_config.py", "save-macros", "--stdin"]
        stdinEnabled: true
        onRunningChanged: {
            if (running && payload) {
                write(payload)
                payload = ""
            }
        }
        stdout: SplitParser { onRead: line => {} }
        stderr: SplitParser { onRead: line => { if (line && line.trim()) console.warn("[EdgeDeck StreamDeck] sysaction stderr:", line.trim()) } }
    }

    Timer {
        id: syncTimer
        interval: 80
        repeat: false
        onTriggered: runtime.syncPhysicalDevices()
    }

    // Reactive observers on single Deck services (M05)
    Connections {
        target: runtime.host
        ignoreUnknownSignals: true
        function onObsChanged() { runtime.scheduleSyncKeys() }
        function onObsMacroChanged() { runtime.scheduleSyncKeys() }
        function onAudioNodesChanged() { runtime.scheduleSyncKeys() }
        function onOverviewOpenChanged() { runtime.scheduleSyncKeys() }
        function onStudioOpenChanged() { runtime.scheduleSyncKeys() }
    }
    Connections {
        target: runtime.host && runtime.host.musicService ? runtime.host.musicService : null
        ignoreUnknownSignals: true
        function onIsPlayingChanged() { runtime.scheduleSyncKeys() }
        function onCurrentTrackChanged() { runtime.scheduleSyncKeys() }
    }
    Connections {
        target: runtime.host && typeof runtime.host.profileGlobalStore === "function" ? runtime.host.profileGlobalStore() : null
        ignoreUnknownSignals: true
        function onCurrentPageChanged() { runtime.scheduleSyncKeys() }
        function onRevisionChanged() { runtime.scheduleSyncKeys() }
    }

    Connections {
        target: runtime.host && runtime.host.weatherService ? runtime.host.weatherService : null
        ignoreUnknownSignals: true
        function onRevisionChanged() { runtime.scheduleSyncKeys() }
    }

    Timer {
        interval: 15 * 60 * 1000
        repeat: true
        running: runtime.available && runtime.configLoaded && (runtime.physicalDevices.length > 0 || (runtime.host && runtime.host.studioOpen))
        onTriggered: runtime._ensureWeatherKeysFetched(false)
    }

    // Periodic lightweight sync for PipeWire mute state, live clocks & countdown timers
    Timer {
        interval: 500
        repeat: true
        running: runtime.available && (runtime.physicalDevices.length > 0 || (runtime.host && runtime.host.studioOpen))
        onTriggered: {
            runtime._tickTimers()
            runtime.scheduleSyncKeys()
        }
    }

    Timer {
        id: multiActionTimer
        interval: 100
        repeat: false
        onTriggered: runtime._drainMultiQueue()
    }

    // M06 isolated runner for standard OS actions (hotkey, text, open, url, command)
    Process {
        id: sysActionRunner
        property string payload: ""
        command: ["python3", "-B", Quickshell.shellDir + "/modules/streamdeck/streamdeck_sysaction.py"]
        stdinEnabled: true
        onRunningChanged: {
            if (running && payload) {
                write(payload)
                payload = ""
            }
        }
        onExited: Qt.callLater(() => runtime._drainSysQueue())
        stdout: SplitParser { onRead: line => {} }
        stderr: SplitParser { onRead: line => { if (line && line.trim()) console.warn("[EdgeDeck StreamDeck] sysaction stderr:", line.trim()) } }
    }

    // One-shot profile config loader
    Process {
        id: configLoader
        command: ["python3", "-B", Quickshell.shellDir + "/modules/streamdeck/streamdeck_config.py", "load"]
        property string lastLine: ""
        function _consume(line) {
            if (!line || !line.trim()) return
            try {
                const msg = JSON.parse(line)
                if (msg && msg.ok && msg.config) {
                    runtime.config = SD.normalizeConfig(msg.config)
                    runtime.configLoaded = true
                    runtime.configRevision += 1
                    if (runtime.useNativeHid && Array.isArray(runtime.physicalDevices) && runtime.physicalDevices.length > 0) {
                        runtime._reconcilePhysicalDevices(runtime.physicalDevices)
                    }
                    runtime._ensureWeatherKeysFetched(false)
                    runtime.scheduleSyncKeys()
                }
            } catch (_) {}
        }
        stdout: SplitParser {
            onRead: line => { configLoader.lastLine = line; configLoader._consume(line) }
        }
        onExited: (code, status) => {
            Qt.callLater(() => {
                if (!runtime.configLoaded && configLoader.lastLine) configLoader._consume(configLoader.lastLine)
                configLoader.lastLine = ""
            })
        }
    }

    // One-shot atomic config saver
    Process {
        id: configSaver
        property string payload: ""
        command: ["python3", "-B", Quickshell.shellDir + "/modules/streamdeck/streamdeck_config.py", "save", "--stdin"]
        stdinEnabled: true
        onRunningChanged: {
            if (running && payload) {
                write(payload)
                payload = ""
            }
        }
        stdout: SplitParser { onRead: line => {} }
        stderr: SplitParser { onRead: line => { if (line && line.trim()) console.warn("[EdgeDeck StreamDeck] sysaction stderr:", line.trim()) } }
    }

    // One-shot M01/M07 plugin action discovery (passive, includes opt-in user plugins)
    Process {
        id: pluginDiscovery
        command: ["python3", "-B", Quickshell.shellDir + "/core/plugin_registry.py", "--include-user"]
        property string buffer: ""
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { pluginDiscovery.buffer += chunk }
        }
        onExited: (code, status) => {
            Qt.callLater(() => {
                try {
                    const reg = JSON.parse(pluginDiscovery.buffer)
                    runtime.pluginActions = SD.mergePluginActions(reg)
                    runtime.scheduleSyncKeys()
                } catch (_) {
                    runtime.pluginActions = []
                }
                pluginDiscovery.buffer = ""
            })
        }
    }

    // Generic M06 isolated Python action runner for handler-based M07 plugins
    Process {
        id: pluginActionRunner
        property string scriptPath: ""
        property string payload: ""
        command: scriptPath ? ["python3", "-B", scriptPath] : ["true"]
        stdinEnabled: true
        onRunningChanged: {
            if (running && payload) {
                write(payload)
                payload = ""
            }
        }
        stdout: SplitParser { onRead: line => {} }
        stderr: SplitParser { onRead: line => { if (line && line.trim()) console.warn("[EdgeDeck StreamDeck] sysaction stderr:", line.trim()) } }
    }

    onConfigLoadedChanged: {
        if (configLoaded && useNativeHid && Array.isArray(physicalDevices) && physicalDevices.length > 0) {
            _reconcilePhysicalDevices(physicalDevices)
        }
    }

    function _reconcilePhysicalDevices(list) {
        if (!runtime.configLoaded || !Array.isArray(list)) return
        const res = SD.reconcilePhysicalDevices(runtime.config, list)
        if (res.changed) runtime._commitConfig(res.config)
        else runtime.configRevision += 1
        for (let j = 0; j < list.length; ++j) {
            const d = list[j]
            if (d && d.serial && d.supported !== false) {
                const cfg = runtime.config.devices && runtime.config.devices[d.serial]
                if (cfg) {
                    if (cfg.enabled === false) {
                        runtime._sendWorker({ type: "blank", serial: d.serial })
                    } else {
                        runtime._sendWorker({ type: "set_brightness", serial: d.serial, brightness: cfg.brightness })
                    }
                }
            }
        }
        runtime.scheduleSyncKeys()
    }

    // Native C++ libhidapi event receiver (zero-Python Stream Deck HID)
    Connections {
        target: Quickshell
        enabled: runtime.useNativeHid
        ignoreUnknownSignals: true
        function onStreamDeckDevicesChanged(devs) {
            const list = []
            if (devs && typeof devs.length === "number") {
                for (let k = 0; k < devs.length; ++k) {
                    if (devs[k]) list.push(devs[k])
                }
            }
            console.log("[EdgeDeck StreamDeck] native devices:", list.length, list.map(d => d.serial + "(" + d.model + ")").join(", "))
            runtime.physicalDevices = list
            if (runtime.configLoaded) {
                runtime._reconcilePhysicalDevices(list)
            } else {
                runtime.configRevision += 1
            }
        }
        function onStreamDeckKeyEvent(serial, keyIndex, pressed) {
            if (pressed === true && serial) runtime.triggerKey(String(serial), Number(keyIndex))
        }
        function onStreamDeckDialTurn(serial, dialIndex, delta) {
            if (serial) runtime.triggerDialTurn(String(serial), Number(dialIndex), Number(delta))
        }
        function onStreamDeckDialPress(serial, dialIndex, pressed) {
            if (pressed === true && serial) runtime.triggerDialPress(String(serial), Number(dialIndex))
        }
        function onStreamDeckTouchEvent(serial, eventType, x, y, x2, y2) {
            if (!serial) return
            const ev = String(eventType || "")
            if (ev === "drag") {
                const dx = Number(x2) - Number(x)
                if (Math.abs(dx) >= 40) {
                    runtime.handleTouchEvent(String(serial), { event: "swipe", delta: dx > 0 ? -1 : 1, x: x, y: y, x2: x2, y2: y2 })
                }
                return
            }
            const mapped = (ev === "short") ? "tap" : ev
            const slot = Math.max(0, Math.min(3, Math.floor(Number(x) / 200)))
            runtime.handleTouchEvent(String(serial), { event: mapped, x: x, y: y, x2: x2, y2: y2, slot: slot })
        }
    }

    // Persistent M06 HID worker (fallback when EDGE_LEGACY_STREAMDECK=1)
    Process {
        id: worker
        command: ["python3", "-u", Quickshell.shellDir + "/modules/streamdeck/streamdeck_worker.py"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (!line || !line.trim()) return
                try {
                    const msg = JSON.parse(line)
                    if (!msg || typeof msg !== "object") return
                    if (msg.type === "status") {
                        runtime.workerStatus = msg
                    } else if (msg.type === "devices") {
                        const devs = Array.isArray(msg.devices) ? msg.devices : []
                        runtime.physicalDevices = devs
                        let changed = false
                        let nextCfg = runtime.config
                        for (let i = 0; i < devs.length; ++i) {
                            const d = devs[i]
                            if (d && d.serial && d.supported !== false && (!nextCfg.devices || !nextCfg.devices[d.serial])) {
                                nextCfg = SD.ensureDeviceConfig(nextCfg, d.serial, d.model, d.name, false)
                                changed = true
                            }
                        }
                        if (changed) runtime._commitConfig(nextCfg)
                        for (let j = 0; j < devs.length; ++j) {
                            const d = devs[j]
                            if (d && d.serial && d.supported !== false) {
                                const cfg = runtime.config.devices && runtime.config.devices[d.serial]
                                if (cfg) {
                    if (cfg.enabled === false) {
                        runtime._sendWorker({ type: "blank", serial: d.serial })
                    } else {
                        runtime._sendWorker({ type: "set_brightness", serial: d.serial, brightness: cfg.brightness })
                    }
                }
                            }
                        }
                        runtime.scheduleSyncKeys()
                    } else if (msg.type === "key_event") {
                        if (msg.pressed === true && msg.serial) {
                            runtime.triggerKey(String(msg.serial), Number(msg.key))
                        }
                    } else if (msg.type === "dial_event") {
                        if (msg.serial) {
                            if (msg.event === "turn") runtime.triggerDialTurn(String(msg.serial), Number(msg.dial), Number(msg.delta))
                            else if (msg.event === "push" && msg.pressed === true) runtime.triggerDialPress(String(msg.serial), Number(msg.dial))
                        }
                    } else if (msg.type === "touch_event") {
                        if (msg.serial) runtime.handleTouchEvent(String(msg.serial), msg)
                    }
                } catch (_) {}
            }
        }
        stderr: SplitParser { onRead: line => {} }
    }
}

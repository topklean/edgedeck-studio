import QtQml
import Quickshell
import Quickshell.Io

QtObject {
    id: collectors
    required property bool needsSystem
    required property bool needsTwitch
    required property bool needsObs
    property var coreDaemon: null
    property var i18n: null
    function tr(key, fallbackText) {
        if (typeof i18n !== "undefined" && i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }
    property var metrics: ({})
    property var cpuHistory: []
    property var stream: ({status:"loading",message:tr("collectors.connecting", "Connexion au collecteur…")})
    property var obs: ({status:"disconnected",obs_connected:false,streaming:false,reconnecting:false,bitrate_kbps:null,fps:null,dropped_frames:null,total_frames:null,duration_ms:null,scenes:[],current_scene:"",preview_scene:"",scene_items:({}),source_filters:({}),reconnect_attempt:0,reconnect_max:0,reconnect_exhausted:false,message:tr("collectors.obsConnecting", "Connexion à OBS…")})
    property bool obsBusy: false
    property string obsCommandError: ""
    property string obsScreenshotSource: ""
    property string obsScreenshotData: ""
    property int obsScreenshotRevision: 0
    signal obsScreenshotReady(string sourceName, string imageData)
    signal obsCommandFinished(bool ok, string message)

    function acceptSystemLine(line) {
        try {
            const sample = JSON.parse(line)
            if (!sample || typeof sample !== "object" || Array.isArray(sample))
                throw new Error("Invalid sample")
            if (sample.cpu !== null && sample.cpu !== undefined &&
                    (typeof sample.cpu !== "number" || !isFinite(sample.cpu)))
                throw new Error("Invalid CPU sample")
            metrics = sample
            if (typeof sample.cpu === "number")
                cpuHistory = cpuHistory.concat([sample.cpu]).slice(-60)
        } catch (e) {
            console.warn("EdgeDeck: invalid system sample")
        }
    }

    function acceptTwitchLine(line) {
        try {
            const sample = JSON.parse(line)
            if (!sample || typeof sample !== "object" || Array.isArray(sample))
                throw new Error("Invalid sample")
            stream = sample
        } catch (e) {
            console.warn("EdgeDeck: invalid Twitch sample")
        }
    }

    function acceptObsLine(line) {
        try {
            const sample = JSON.parse(line)
            if (!sample || typeof sample !== "object" || Array.isArray(sample))
                throw new Error("Invalid sample")
            if (sample.type === "obs_screenshot") {
                if (sample.ok === true && typeof sample.imageData === "string" && sample.imageData.length > 0) {
                    obsScreenshotSource = typeof sample.source === "string" ? sample.source : ""
                    obsScreenshotData = sample.imageData
                    obsScreenshotRevision += 1
                    obsScreenshotReady(obsScreenshotSource, obsScreenshotData)
                }
                return
            }
            if (sample.type === "obs_command") {
                if (typeof sample.ok !== "boolean")
                    throw new Error("Invalid OBS command response")
                obsBusy = false
                if (sample.ok === true) {
                    obsCommandError = ""
                    if (typeof sample.current_scene === "string" && sample.current_scene.length > 0)
                        obs = Object.assign({}, obs, {current_scene: sample.current_scene})
                    else if (typeof sample.scene === "string" && typeof sample.source === "string" && typeof sample.enabled === "boolean") {
                        const existingMap = obs && obs.scene_items && typeof obs.scene_items === "object" && !Array.isArray(obs.scene_items) ? obs.scene_items : ({})
                        const prevList = Array.isArray(existingMap[sample.scene]) ? existingMap[sample.scene] : null
                        if (prevList) {
                            const updatedList = prevList.map(entry => {
                                if (entry && entry.name === sample.source && (sample.item_id === undefined || entry.id === sample.item_id))
                                    return Object.assign({}, entry, {enabled: sample.enabled})
                                return entry
                            })
                            const updatedMap = Object.assign({}, existingMap)
                            updatedMap[sample.scene] = updatedList
                            obs = Object.assign({}, obs, {scene_items: updatedMap})
                        }
                    } else if (typeof sample.source === "string" && typeof sample.filter === "string" && typeof sample.enabled === "boolean") {
                        const existingFilters = obs && obs.source_filters && typeof obs.source_filters === "object" && !Array.isArray(obs.source_filters) ? obs.source_filters : ({})
                        const prevFilters = Array.isArray(existingFilters[sample.source]) ? existingFilters[sample.source] : null
                        if (prevFilters) {
                            const updatedFilters = prevFilters.map(entry => {
                                if (entry && entry.name === sample.filter)
                                    return Object.assign({}, entry, {enabled: sample.enabled})
                                return entry
                            })
                            const updatedFilterMap = Object.assign({}, existingFilters)
                            updatedFilterMap[sample.source] = updatedFilters
                            obs = Object.assign({}, obs, {source_filters: updatedFilterMap})
                        }
                    }
                    obsCommandFinished(true, "")
                } else {
                    obsCommandError = typeof sample.message === "string" && sample.message.length > 0 ? sample.message : tr("collectors.obsCommandRefused", "Commande OBS refusée.")
                    obsCommandFinished(false, obsCommandError)
                }
                return
            }
            if (sample.bitrate_kbps !== null && sample.bitrate_kbps !== undefined &&
                    (typeof sample.bitrate_kbps !== "number" || !isFinite(sample.bitrate_kbps)))
                throw new Error("Invalid OBS bitrate")
            if (sample.fps !== null && sample.fps !== undefined &&
                    (typeof sample.fps !== "number" || !isFinite(sample.fps)))
                throw new Error("Invalid OBS fps")
            if (sample.scenes !== undefined && (!Array.isArray(sample.scenes) || !sample.scenes.every(s => typeof s === "string")))
                throw new Error("Invalid OBS scenes")
            if (sample.scene_items !== undefined) {
                if (!sample.scene_items || typeof sample.scene_items !== "object" || Array.isArray(sample.scene_items))
                    throw new Error("Invalid OBS scene_items")
                for (const key of Object.keys(sample.scene_items)) {
                    const list = sample.scene_items[key]
                    if (!Array.isArray(list) || !list.every(it => it && typeof it === "object" && typeof it.name === "string" && typeof it.enabled === "boolean" && typeof it.id === "number" && isFinite(it.id)))
                        throw new Error("Invalid OBS scene_items entry")
                }
            }
            if (sample.source_filters !== undefined) {
                if (!sample.source_filters || typeof sample.source_filters !== "object" || Array.isArray(sample.source_filters))
                    throw new Error("Invalid OBS source_filters")
                for (const key of Object.keys(sample.source_filters)) {
                    const list = sample.source_filters[key]
                    if (!Array.isArray(list) || !list.every(it => it && typeof it === "object" && typeof it.name === "string" && typeof it.enabled === "boolean" && (it.kind === undefined || typeof it.kind === "string")))
                        throw new Error("Invalid OBS source_filters entry")
                }
            }
            obs = sample
            if (sample.obs_connected === true) {
                obsCommandError = ""
            } else {
                const wasBusy = obsBusy
                obsBusy = false
                if (wasBusy) obsCommandFinished(false, tr("collectors.obsDisconnected", "OBS Studio déconnecté."))
            }
        } catch (e) {
            console.warn("EdgeDeck: invalid OBS sample")
        }
    }

    function switchObsScene(sceneName) {
        if (obsBusy || typeof sceneName !== "string" || sceneName.length === 0 || sceneName.length > 256)
            return false
        if (!obs || obs.obs_connected !== true || obs.current_scene === sceneName)
            return false
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        obsProc.write(JSON.stringify({action: "set_scene", scene: sceneName}) + "\n")
        return true
    }

    function setObsSceneItem(sceneName, sourceName, enabled) {
        if (obsBusy || typeof sceneName !== "string" || sceneName.length === 0 || sceneName.length > 256)
            return false
        if (typeof sourceName !== "string" || sourceName.length === 0 || sourceName.length > 256)
            return false
        if (typeof enabled !== "boolean")
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        obsProc.write(JSON.stringify({action: "set_scene_item", scene: sceneName, source: sourceName, enabled: enabled}) + "\n")
        return true
    }

    function toggleObsSceneItem(sceneName, sourceName) {
        if (obsBusy || typeof sceneName !== "string" || sceneName.length === 0 || sceneName.length > 256)
            return false
        if (typeof sourceName !== "string" || sourceName.length === 0 || sourceName.length > 256)
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        obsProc.write(JSON.stringify({action: "toggle_scene_item", scene: sceneName, source: sourceName}) + "\n")
        return true
    }

    function setObsSourceFilter(sourceName, filterName, enabled) {
        if (obsBusy || typeof sourceName !== "string" || sourceName.length === 0 || sourceName.length > 256)
            return false
        if (typeof filterName !== "string" || filterName.length === 0 || filterName.length > 256)
            return false
        if (typeof enabled !== "boolean")
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        obsProc.write(JSON.stringify({action: "set_source_filter", source: sourceName, filter: filterName, enabled: enabled}) + "\n")
        return true
    }

    function toggleObsSourceFilter(sourceName, filterName) {
        if (obsBusy || typeof sourceName !== "string" || sourceName.length === 0 || sourceName.length > 256)
            return false
        if (typeof filterName !== "string" || filterName.length === 0 || filterName.length > 256)
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        obsProc.write(JSON.stringify({action: "toggle_source_filter", source: sourceName, filter: filterName}) + "\n")
        return true
    }

    function requestObsPreviewFrame(sourceName, width) {
        if (typeof sourceName !== "string" || sourceName.trim().length === 0)
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        if (!obsProc || !obsProc.running)
            return false
        const w = Math.max(160, Math.min(960, Math.round(Number(width) || 480)))
        obsProc.write(JSON.stringify({ action: "get_source_screenshot", sourceName: sourceName.trim(), imageWidth: w }) + "\n")
        return true
    }

    function sendObsAction(action, payload) {
        if (obsBusy || typeof action !== "string" || action.length === 0 || action.length > 64)
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        const msg = Object.assign({}, (payload && typeof payload === "object") ? payload : {}, { action: action })
        obsProc.write(JSON.stringify(msg) + "\n")
        return true
    }

    function reconnectObs() {
        if (!needsObs || !obsProc)
            return false
        if (!obsProc.running) {
            obsProc.running = true
            return true
        }
        obsProc.write('{"action":"reconnect"}\n')
        return true
    }

    readonly property Process systemWorker: Process {
        id: sysProc
        command: ["python3", "-u", Quickshell.shellDir + "/backend/monitoring.py"]
        stdout: SplitParser { onRead: line => collectors.acceptSystemLine(line) }
    }
    readonly property Process twitchWorker: Process {
        id: twitchProc
        command: ["python3", "-u", Quickshell.shellDir + "/backend/collector.py", "twitch"]
        stdout: SplitParser { onRead: line => collectors.acceptTwitchLine(line) }
    }
    readonly property Process obsWorker: Process {
        id: obsProc
        command: ["python3", "-u", Quickshell.shellDir + "/backend/obs_stream.py"]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => collectors.acceptObsLine(line) }
        onExited: (code, status) => {
            const wasBusy = collectors.obsBusy
            collectors.obsBusy = false
            if (wasBusy) collectors.obsCommandFinished(false, "Connexion OBS interrompue.")
        }
    }

    readonly property bool useCoreHal: !!(coreDaemon && coreDaemon.ready)

    onNeedsSystemChanged: if (sysProc) sysProc.running = needsSystem
    onNeedsTwitchChanged: if (twitchProc) twitchProc.running = needsTwitch
    onNeedsObsChanged: if (obsProc) obsProc.running = needsObs

    function restartProfileCollectors() {
        if (twitchProc && twitchProc.running) twitchProc.running = false
        if (obsProc && obsProc.running) obsProc.running = false
        obsBusy = false
        obsCommandError = ""
        stream = ({status:"loading", message:tr("collectors.connecting", "Connexion au collecteur…")})
        obs = ({status:"disconnected",obs_connected:false,streaming:false,reconnecting:false,bitrate_kbps:null,fps:null,dropped_frames:null,total_frames:null,duration_ms:null,scenes:[],current_scene:"",preview_scene:"",scene_items:({}),source_filters:({}),reconnect_attempt:0,reconnect_max:0,reconnect_exhausted:false,message:tr("collectors.obsConnecting", "Connexion à OBS…")})
        Qt.callLater(checkCollectors)
    }

    // Called at shell startup and periodically. Chat has a separate retry policy.
    function checkCollectors() {
        if (needsSystem && !sysProc.running) sysProc.running = true
        if (needsTwitch && !twitchProc.running) twitchProc.running = true
        if (needsObs && !obsProc.running) obsProc.running = true
    }
    readonly property Timer coreHalTimer: Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: collectors.needsSystem && collectors.useCoreHal
        onTriggered: {
            if (!collectors.coreDaemon || !collectors.coreDaemon.ready) return
            collectors.coreDaemon.rpcCall("hal.metrics", {}, function(resp) {
                if (!resp || !resp.ok || !resp.result) return
                const r = resp.result
                const prev = collectors.metrics && typeof collectors.metrics === "object" ? collectors.metrics : ({})
                const prevMon = (prev.monitor && typeof prev.monitor === "object") ? Object.assign({}, prev.monitor) : ({})
                function setDef(kind, val, maxVal) {
                    if (typeof val !== "number" || !isFinite(val)) return
                    if (!Array.isArray(prevMon[kind]) || prevMon[kind].length === 0) {
                        const row = { id: "default", name: kind, value: Math.round(val * 10) / 10 }
                        if (typeof maxVal === "number") row.max = maxVal
                        prevMon[kind] = [row]
                    }
                }
                const cpuVal = typeof r.cpuPercent === "number" ? Math.round(r.cpuPercent * 10) / 10 : prev.cpu
                const ramPct = typeof r.memPercent === "number" ? Math.round(r.memPercent * 10) / 10 : prev.ram
                const ramUsed = typeof r.memUsedMb === "number" ? Math.round((r.memUsedMb / 1024.0) * 10) / 10 : prev.ram_used
                const ramTotal = typeof r.memTotalMb === "number" ? Math.round((r.memTotalMb / 1024.0) * 10) / 10 : prev.ram_total
                setDef("cpu", cpuVal, 100)
                setDef("ram", ramPct, 100)
                setDef("ram_used", ramUsed, ramTotal)
                setDef("ram_total", ramTotal)
                if (typeof r.cpuTempC === "number" && r.cpuTempC > 0) setDef("temp", r.cpuTempC, 100)
                if (typeof r.gpuPercent === "number" && r.gpuPercent >= 0) setDef("gpu", r.gpuPercent, 100)
                if (typeof r.gpuTempC === "number" && r.gpuTempC > 0) setDef("gpu_temp", r.gpuTempC, 100)
                if (typeof r.netRxKbps === "number" && r.netRxKbps >= 0) setDef("rx", r.netRxKbps / 1024.0)
                if (typeof r.netTxKbps === "number" && r.netTxKbps >= 0) setDef("tx", r.netTxKbps / 1024.0)
                if (typeof r.diskPercent === "number" && r.diskPercent >= 0) setDef("disk", r.diskPercent, 100)
                if (typeof r.uptimeSec === "number") setDef("uptime", r.uptimeSec)

                const merged = Object.assign({}, prev, {
                    cpu: cpuVal,
                    ram: ramPct,
                    ram_pct: ramPct,
                    ram_used: ramUsed,
                    ram_used_gb: ramUsed,
                    ram_total: ramTotal,
                    ram_total_gb: ramTotal,
                    uptime: typeof r.uptimeSec === "number" ? r.uptimeSec : prev.uptime,
                    uptime_sec: typeof r.uptimeSec === "number" ? r.uptimeSec : prev.uptime_sec,
                    monitor: prevMon
                })
                if (typeof r.cpuTempC === "number" && r.cpuTempC > 0) merged.cpu_temp = Math.round(r.cpuTempC * 10) / 10
                if (typeof r.netRxKbps === "number" && r.netRxKbps >= 0) merged.net_down_kbps = Math.round(r.netRxKbps * 10) / 10
                if (typeof r.netTxKbps === "number" && r.netTxKbps >= 0) merged.net_up_kbps = Math.round(r.netTxKbps * 10) / 10
                if (typeof r.gpuPercent === "number" && r.gpuPercent >= 0) merged.gpu = Math.round(r.gpuPercent * 10) / 10
                if (typeof r.gpuTempC === "number" && r.gpuTempC > 0) merged.gpu_temp = Math.round(r.gpuTempC * 10) / 10
                if (typeof r.diskPercent === "number" && r.diskPercent >= 0) merged.disk_pct = Math.round(r.diskPercent * 10) / 10
                if (typeof r.diskUsedGb === "number" && r.diskUsedGb >= 0) merged.disk_used_gb = Math.round(r.diskUsedGb * 10) / 10
                if (typeof r.diskTotalGb === "number" && r.diskTotalGb > 0) merged.disk_total_gb = Math.round(r.diskTotalGb * 10) / 10
                collectors.metrics = merged
                if (typeof merged.cpu === "number")
                    collectors.cpuHistory = collectors.cpuHistory.concat([merged.cpu]).slice(-60)
            })
        }
    }

    readonly property Timer watchdog: Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: collectors.checkCollectors()
    }
}

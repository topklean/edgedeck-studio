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
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            obsCommandError = ""
            coreDaemon.rpcCall("obs.switchScene", { sceneName: sceneName }, function(resp) {
                const ok = !!(resp && resp.ok)
                if (!ok) obsCommandError = (resp && resp.error) || tr("collectors.obsCommandRefused", "Commande OBS refusée.")
                obsCommandFinished(ok, ok ? "" : obsCommandError)
            })
            return true
        }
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
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            const list = (obs.scene_items && Array.isArray(obs.scene_items[sceneName])) ? obs.scene_items[sceneName] : []
            const found = list.find(it => it && it.name === sourceName)
            if (!found) return false
            obsCommandError = ""
            coreDaemon.rpcCall("obs.setSceneItem", { sceneName: sceneName, itemId: Number(found.id), enabled: enabled }, function(resp) {
                const ok = !!(resp && resp.ok)
                if (!ok) obsCommandError = (resp && resp.error) || tr("collectors.obsCommandRefused", "Commande OBS refusée.")
                obsCommandFinished(ok, ok ? "" : obsCommandError)
            })
            return true
        }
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
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            const list = (obs.scene_items && Array.isArray(obs.scene_items[sceneName])) ? obs.scene_items[sceneName] : []
            const found = list.find(it => it && it.name === sourceName)
            if (!found) return false
            return setObsSceneItem(sceneName, sourceName, !found.enabled)
        }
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
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            obsCommandError = ""
            coreDaemon.rpcCall("obs.setSourceFilter", { sourceName: sourceName, filterName: filterName, enabled: enabled }, function(resp) {
                const ok = !!(resp && resp.ok)
                if (!ok) obsCommandError = (resp && resp.error) || tr("collectors.obsCommandRefused", "Commande OBS refusée.")
                obsCommandFinished(ok, ok ? "" : obsCommandError)
            })
            return true
        }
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
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            const list = (obs.source_filters && Array.isArray(obs.source_filters[sourceName])) ? obs.source_filters[sourceName] : []
            const found = list.find(it => it && it.name === filterName)
            if (!found) return false
            return setObsSourceFilter(sourceName, filterName, !found.enabled)
        }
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
        const w = Math.max(160, Math.min(960, Math.round(Number(width) || 480)))
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            obsScreenshotSource = sourceName.trim()
            coreDaemon.rpcCall("obs.screenshot", { sourceName: obsScreenshotSource, width: w }, function() {})
            return true
        }
        if (!obsProc || !obsProc.running)
            return false
        obsProc.write(JSON.stringify({ action: "get_source_screenshot", sourceName: sourceName.trim(), imageWidth: w }) + "\n")
        return true
    }

    function sendObsAction(action, payload) {
        if (obsBusy || typeof action !== "string" || action.length === 0 || action.length > 64)
            return false
        if (!obs || obs.obs_connected !== true)
            return false
        const msg = Object.assign({}, (payload && typeof payload === "object") ? payload : {}, { action: action })
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            obsCommandError = ""
            coreDaemon.rpcCall("obs.action", msg, function(resp) {
                const ok = !!(resp && resp.ok)
                obsCommandFinished(ok, ok ? "" : ((resp && resp.error) || ""))
            })
            return true
        }
        if (!obsProc || !obsProc.running)
            return false
        obsBusy = true
        obsCommandError = ""
        obsProc.write(JSON.stringify(msg) + "\n")
        return true
    }

    function reconnectObs() {
        if (!needsObs)
            return false
        if (useCoreObs && coreDaemon && coreDaemon.ready) {
            _obsCoreConnected = false
            _connectCoreObs()
            return true
        }
        if (!obsProc)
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
    readonly property bool useCoreMonitor: useCoreHal && Quickshell.env("EDGE_LEGACY_MONITOR") !== "1"
    readonly property bool useCoreObs: useCoreHal && Quickshell.env("EDGE_LEGACY_OBS") !== "1"
    property bool _obsCoreConnected: false

    function _connectCoreObs() {
        if (!useCoreObs || !needsObs || _obsCoreConnected || !coreDaemon) return
        _obsCoreConnected = true
        coreDaemon.rpcCall("obs.config.load", {}, function(resp) {
            if (!resp || !resp.ok || !resp.result || !resp.result.exists || !resp.result.config) {
                console.warn("[EdgeDeck OBS Core] obs.json introuvable, fallback obs_stream.py")
                _obsCoreConnected = false
                if (obsProc && !obsProc.running) obsProc.running = true
                return
            }
            const cfg = resp.result.config
            const host = String(cfg.host || "127.0.0.1")
            const port = Number(cfg.port) || 4455
            const pw = String(cfg.password || "")
            console.log("[EdgeDeck OBS Core] connexion ws://" + host + ":" + port + " (" + (resp.result.path || "") + ")")
            coreDaemon.rpcCall("obs.connect", { host: host, port: port, password: pw }, function(cr) {
                if (!cr || !cr.ok) {
                    console.warn("[EdgeDeck OBS Core] échec obs.connect:", JSON.stringify(cr))
                    _obsCoreConnected = false
                }
            })
        })
    }

    readonly property Connections obsCoreConn: Connections {
        target: collectors.coreDaemon
        enabled: collectors.useCoreObs
        function onObsStateUpdated(st) {
            if (!st) return
            const prev = collectors.obs && typeof collectors.obs === "object" ? collectors.obs : ({})
            const conn = !!st.connected
            const streaming = !!st.streaming
            const reconn = !!st.reconnecting
            const statusStr = !conn ? "disconnected" : (streaming ? (reconn ? "reconnecting" : "live") : "idle")
            collectors.obs = Object.assign({}, prev, {
                status: statusStr,
                obs_connected: conn,
                streaming: streaming,
                reconnecting: reconn,
                recording: !!st.recording,
                recording_paused: !!st.recordingPaused,
                replay_active: !!st.replayActive,
                virtualcam_active: !!st.virtualcamActive,
                studio_mode: !!st.studioMode,
                current_collection: typeof st.currentCollection === "string" ? st.currentCollection : (prev.current_collection || ""),
                collections: Array.isArray(st.collections) ? st.collections : (prev.collections || []),
                current_profile: typeof st.currentProfile === "string" ? st.currentProfile : (prev.current_profile || ""),
                profiles: Array.isArray(st.profiles) ? st.profiles : (prev.profiles || []),
                inputs: Array.isArray(st.inputs) ? st.inputs : (prev.inputs || []),
                bitrate_kbps: (typeof st.bitrateKbps === "number" && isFinite(st.bitrateKbps)) ? Math.round(st.bitrateKbps) : (streaming ? prev.bitrate_kbps : null),
                fps: (typeof st.fps === "number" && isFinite(st.fps)) ? Math.round(st.fps * 10) / 10 : prev.fps,
                dropped_frames: (typeof st.droppedFrames === "number" && isFinite(st.droppedFrames)) ? st.droppedFrames : (streaming ? prev.dropped_frames : null),
                total_frames: (typeof st.totalFrames === "number" && isFinite(st.totalFrames)) ? st.totalFrames : (streaming ? prev.total_frames : null),
                duration_ms: (typeof st.durationMs === "number" && isFinite(st.durationMs)) ? st.durationMs : (streaming ? prev.duration_ms : null),
                scenes: Array.isArray(st.scenes) ? st.scenes : (prev.scenes || []),
                scene_items: (st.sceneItems && typeof st.sceneItems === "object") ? st.sceneItems : (prev.scene_items || ({})),
                source_filters: (st.sourceFilters && typeof st.sourceFilters === "object") ? st.sourceFilters : (prev.source_filters || ({})),
                current_scene: typeof st.currentScene === "string" ? st.currentScene : (prev.current_scene || ""),
                preview_scene: typeof st.previewScene === "string" ? st.previewScene : (prev.preview_scene || ""),
                message: conn ? (streaming ? "OBS Studio · En direct" : "OBS connecté · Stream hors ligne") : (st.lastError || tr("collectors.obsDisconnected", "OBS Studio déconnecté."))
            })
        }
        function onCoreEvent(ev, data) {
            if (ev === "obs.screenshot" && data && data.ok && typeof data.imageData === "string") {
                collectors.obsScreenshotData = data.imageData
                collectors.obsScreenshotRevision += 1
                collectors.obsScreenshotReady(collectors.obsScreenshotSource, data.imageData)
            }
        }
    }

    onNeedsSystemChanged: if (sysProc) sysProc.running = needsSystem && !useCoreMonitor
    onUseCoreMonitorChanged: if (sysProc) sysProc.running = needsSystem && !useCoreMonitor
    onNeedsTwitchChanged: if (twitchProc) twitchProc.running = needsTwitch
    onNeedsObsChanged: {
        if (obsProc) obsProc.running = needsObs && !useCoreObs
        if (needsObs && useCoreObs) _connectCoreObs()
    }
    onUseCoreObsChanged: {
        if (obsProc) obsProc.running = needsObs && !useCoreObs
        if (needsObs && useCoreObs) _connectCoreObs()
    }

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
        if (needsSystem && !useCoreMonitor && !sysProc.running) sysProc.running = true
        else if (useCoreMonitor && sysProc && sysProc.running) sysProc.running = false
        if (needsTwitch && !twitchProc.running) twitchProc.running = true
        if (needsObs && !useCoreObs && !obsProc.running) obsProc.running = true
        else if (useCoreObs) {
            if (obsProc && obsProc.running) obsProc.running = false
            if (needsObs) _connectCoreObs()
        }
    }
    property var monitorCapabilities: ({})
    property bool _capsFetched: false
    property var pingTargets: []
    property var dnsTargets: []
    function refreshMonitorCapabilities() {
        if (!coreDaemon || !coreDaemon.ready) return
        coreDaemon.rpcCall("hal.monitor.capabilities", {}, function(resp) {
            if (resp && resp.ok && resp.result) {
                collectors.monitorCapabilities = resp.result
                collectors._capsFetched = true
            }
        })
    }
    readonly property Timer coreHalTimer: Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: collectors.needsSystem && collectors.useCoreHal
        onTriggered: {
            if (!collectors.coreDaemon || !collectors.coreDaemon.ready) return
            const rpcParams = {}
            if (Array.isArray(collectors.pingTargets) && collectors.pingTargets.length > 0)
                rpcParams.pingTargets = collectors.pingTargets
            if (Array.isArray(collectors.dnsTargets) && collectors.dnsTargets.length > 0)
                rpcParams.dnsTargets = collectors.dnsTargets
            collectors.coreDaemon.rpcCall("hal.monitor.sample", rpcParams, function(resp) {
                if (!resp || !resp.ok || !resp.result) return
                if (!collectors._capsFetched) collectors.refreshMonitorCapabilities()
                const r = resp.result
                const prev = collectors.metrics && typeof collectors.metrics === "object" ? collectors.metrics : ({})
                const prevMon = (prev.monitor && typeof prev.monitor === "object") ? Object.assign({}, prev.monitor) : ({})
                const incomingMon = (r.monitor && typeof r.monitor === "object") ? r.monitor : ({})
                // Always overwrite with fresh live samples (never freeze on first sample!)
                for (const k of Object.keys(incomingMon)) {
                    if (Array.isArray(incomingMon[k])) {
                        prevMon[k] = incomingMon[k]
                    }
                }
                const merged = Object.assign({}, prev, {
                    sampleTime: typeof r.sampleTime === "number" ? r.sampleTime : (Date.now() / 1000),
                    cpu: typeof r.cpu === "number" ? Math.round(r.cpu * 10) / 10 : prev.cpu,
                    ram: typeof r.ram === "number" ? Math.round(r.ram * 10) / 10 : prev.ram,
                    ram_pct: typeof r.ram === "number" ? Math.round(r.ram * 10) / 10 : prev.ram_pct,
                    ram_used: typeof r.ram_used === "number" ? Math.round(r.ram_used * 10) / 10 : prev.ram_used,
                    ram_total: typeof r.ram_total === "number" ? Math.round(r.ram_total * 10) / 10 : prev.ram_total,
                    uptime: typeof r.uptime === "number" ? r.uptime : prev.uptime,
                    monitor: prevMon
                })
                if (typeof r.temp === "number" && r.temp > 0) {
                    merged.temp = Math.round(r.temp * 10) / 10
                    merged.cpu_temp = merged.temp
                }
                if (typeof r.gpu === "number" && r.gpu >= 0) merged.gpu = Math.round(r.gpu * 10) / 10
                if (typeof r.gpu_temp === "number" && r.gpu_temp > 0) merged.gpu_temp = Math.round(r.gpu_temp * 10) / 10
                if (typeof r.gpu_name === "string" && r.gpu_name.length > 0) merged.gpu_name = r.gpu_name
                if (typeof r.vram === "number" && r.vram >= 0) merged.vram = Math.round(r.vram * 10) / 10
                if (typeof r.vram_total === "number" && r.vram_total > 0) merged.vram_total = Math.round(r.vram_total * 10) / 10
                if (typeof r.rx === "number" && r.rx >= 0) merged.rx = Math.round(r.rx * 100) / 100
                if (typeof r.tx === "number" && r.tx >= 0) merged.tx = Math.round(r.tx * 100) / 100
                if (typeof r.disk === "number" && r.disk >= 0) {
                    merged.disk = Math.round(r.disk * 10) / 10
                    merged.disk_pct = merged.disk
                }
                if (typeof r.disk_free === "number" && r.disk_free >= 0) merged.disk_free = Math.round(r.disk_free * 10) / 10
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

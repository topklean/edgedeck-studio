import QtQml
import Quickshell
import Quickshell.Io

QtObject {
    id: collectors
    required property bool needsSystem
    required property bool needsTwitch
    required property bool needsObs
    property var metrics: ({})
    property var cpuHistory: []
    property var stream: ({status:"loading",message:"Connexion au collecteur…"})
    property var obs: ({status:"disconnected",obs_connected:false,streaming:false,reconnecting:false,bitrate_kbps:null,fps:null,dropped_frames:null,total_frames:null,duration_ms:null,scenes:[],current_scene:"",preview_scene:"",reconnect_attempt:0,reconnect_max:0,reconnect_exhausted:false,message:"Connexion à OBS…"})
    property bool obsBusy: false
    property string obsCommandError: ""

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
            if (sample.type === "obs_command") {
                if (typeof sample.ok !== "boolean")
                    throw new Error("Invalid OBS command response")
                obsBusy = false
                if (sample.ok === true) {
                    obsCommandError = ""
                    if (typeof sample.current_scene === "string" && sample.current_scene.length > 0)
                        obs = Object.assign({}, obs, {current_scene: sample.current_scene})
                } else {
                    obsCommandError = typeof sample.message === "string" && sample.message.length > 0 ? sample.message : "Commande OBS refusée."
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
            obs = sample
            if (sample.obs_connected === true) {
                obsCommandError = ""
            } else {
                obsBusy = false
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
        onExited: (code, status) => { collectors.obsBusy = false }
    }

    onNeedsSystemChanged: if (sysProc) sysProc.running = needsSystem
    onNeedsTwitchChanged: if (twitchProc) twitchProc.running = needsTwitch
    onNeedsObsChanged: if (obsProc) obsProc.running = needsObs

    // Called at shell startup and periodically. Chat has a separate retry policy.
    function checkCollectors() {
        if (needsSystem && !sysProc.running) sysProc.running = true
        if (needsTwitch && !twitchProc.running) twitchProc.running = true
        if (needsObs && !obsProc.running) obsProc.running = true
    }
    readonly property Timer watchdog: Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: collectors.checkCollectors()
    }
}

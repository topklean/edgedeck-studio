import QtQml
import Quickshell
import Quickshell.Io

QtObject {
    id: collectors
    required property bool needsSystem
    required property bool needsTwitch
    property var metrics: ({})
    property var cpuHistory: []
    property var stream: ({status:"loading",message:"Connexion au collecteur…"})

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

    onNeedsSystemChanged: if (sysProc) sysProc.running = needsSystem
    onNeedsTwitchChanged: if (twitchProc) twitchProc.running = needsTwitch

    // Called at shell startup and periodically. Chat has a separate retry policy.
    function checkCollectors() {
        if (needsSystem && !sysProc.running) sysProc.running = true
        if (needsTwitch && !twitchProc.running) twitchProc.running = true
    }
    readonly property Timer watchdog: Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: collectors.checkCollectors()
    }
}

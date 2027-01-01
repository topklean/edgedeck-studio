pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../Devices.js" as Devices
import "../../../core/DeckTarget.js" as Targets

// Shell lifetime, independent of Studio and its deferred tab Loader.
Singleton {
    id: runtime
    // Expose the QObject, not the QML singleton type wrapper.
    readonly property QtObject instance: runtime
    property bool started: false
    property int revision: 0
    readonly property bool lab: !!Quickshell.env("EDGE_LAB")
    readonly property bool available: started && !lab
    readonly property var screens: readNativeScreens(revision)
    readonly property var edge: Devices.combinedEdge(screens, Targets.resolveDeck, probe.result)
    readonly property var result: probe.result
    readonly property string scanState: probe.state
    readonly property bool scanBusy: probe.busy
    property bool writing: false
    property string writeState: "idle"
    property string requestJson: ""
    function startup() {
        if (!lab) started = true
    }
    function readNativeScreens(revision) {
        const snapshots = []
        if (!available) return snapshots
        for (const screen of Quickshell.screens)
            snapshots.push(screen ? {name: screen.name, width: screen.width, height: screen.height,
                                     model: screen.model, serialNumber: screen.serialNumber,
                                     scale: screen.devicePixelRatio, density: screen.physicalPixelDensity,
                                     x: screen.x, y: screen.y} : null)
        return snapshots
    }
    function scan() {
        if (!available || writing || probe.busy) return false
        revision = revision === 2147483647 ? 0 : revision + 1
        return probe.start(true)
    }
    DeviceProbe {
        id: probe
        active: runtime.available
        sourceKey: Devices.scanKey(runtime.screens)
        automatic: true
        suspended: runtime.writing
        qtEdgeName: {
            const qt = Devices.identifyEdge(runtime.screens, Targets.resolveDeck)
            return qt.target && /^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$/.test(qt.target.name) ? qt.target.name : ""
        }
    }
    function apply(kind, value, code) {
        if (!available || writing || probe.busy || !edge.target || !result || result.status !== "resolved") return false
        const target = result.target
        if (!target || target.name !== (edge.target.probeName || edge.target.name) || !target.serial) return false
        if (!Devices.canApply(target, kind, value, code)) return false
        requestJson = JSON.stringify({name:target.name, serial:target.serial,
            backend:target.display ? target.display.backend : "", kind:kind, value:value, code:code || ""})
        writeState = "applying"
        writing = true
        writer.running = true
        return true
    }
    function decide(keep) {
        if (!writing || writeState !== "confirm" || !writer.running) return false
        writeState = keep ? "confirming" : "restoring"
        writer.write(keep ? "keep\n" : "revert\n")
        return true
    }
    // Hiding the UI cannot confirm a change; cancel once the confirmation
    // becomes available, or let the subprocess deadline revert it.
    function cancel() { return decide(false) }
    Process {
        id: writer
        command: ["python3", "-B", Quickshell.shellDir + "/plugins/devices/device_apply.py", "--request", runtime.requestJson]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const state = JSON.parse(line).state
                    if (["confirm","restoring","applied","unchanged","rolled_back","rollback_failed","refused"].includes(state))
                        runtime.writeState = state
                } catch (_) { runtime.writeState = "error" }
            }
        }
        stderr: SplitParser { onRead: line => {} }
        onExited: (code, status) => {
            Qt.callLater(() => {
                if (["applying","confirm","confirming","restoring"].includes(runtime.writeState))
                    runtime.writeState = "error"
                runtime.writing = false
            })
        }
    }
}

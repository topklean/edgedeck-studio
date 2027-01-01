import QtQuick
import Quickshell
import Quickshell.Io

// Native boundary: one bounded, read-only snapshot per activation or identity change.
QtObject {
    id: adapter
    required property bool active
    required property string sourceKey
    required property string qtEdgeName
    property bool automatic: false
    property bool suspended: false
    property bool ready: false
    property bool autoPending: false
    property var result: null
    property string state: "idle"
    property string requestedKey: ""
    property bool accepting: false
    property bool includeDdc: Quickshell.env("EDGE_PROBE_DDC") === "1"
    property int requestToken: 0
    function advanceToken() { requestToken = requestToken === 2147483647 ? 0 : requestToken + 1 }
    readonly property bool busy: (!!worker && worker.running) || state === "loading"

    function invalidate() {
        autoPending = false
        if (settle) settle.stop()
        accepting = false
        advanceToken()
        result = null
        state = "idle"
        if (deadline) deadline.stop()
        if (worker && worker.running) worker.running = false
    }
    function scheduleAutomatic() {
        if (!ready || !automatic || !active || suspended) return
        autoPending = true
        state = "scheduled"
        settle.restart()
    }
    function start(withDdc) {
        if (!active || busy || suspended) return false
        autoPending = false
        settle.stop()
        includeDdc = (withDdc !== undefined) ? !!withDdc : (Quickshell.env("EDGE_PROBE_DDC") === "1")
        requestedKey = sourceKey
        advanceToken()
        accepting = true
        state = "loading"
        worker.running = true
        deadline.restart()
        return true
    }
    onSuspendedChanged: if (!suspended) { invalidate(); scheduleAutomatic() }
    onActiveChanged: {
        invalidate()
        if (active) scheduleAutomatic()
    }
    onSourceKeyChanged: {
        invalidate()
        scheduleAutomatic()
    }
    Component.onCompleted: {
        ready = true
        scheduleAutomatic()
    }

    // One-shot debounce for initial activation and hotplug; never polling.
    readonly property Timer settle: Timer {
        interval: 180
        repeat: false
        onTriggered: if (adapter.autoPending && !adapter.busy) adapter.start(Quickshell.env("EDGE_PROBE_DDC") === "1")
    }

    readonly property Timer deadline: Timer {
        interval: 55000
        repeat: false
        onTriggered: {
            adapter.accepting = false
            adapter.result = null
            adapter.state = "timeout"
            adapter.worker.running = false
        }
    }
    readonly property Process worker: Process {
        command: adapter.includeDdc
            ? ["python3", "-B", Quickshell.shellDir + "/plugins/devices/device_probe.py", "--request", String(adapter.requestToken), "--qt-edge", adapter.qtEdgeName]
            : ["python3", "-B", Quickshell.shellDir + "/plugins/devices/device_probe.py", "--request", String(adapter.requestToken), "--qt-edge", adapter.qtEdgeName, "--skip-ddc"]
        stdout: SplitParser {
            onRead: line => {
                if (!adapter.accepting || !adapter.active || adapter.requestedKey !== adapter.sourceKey) return
                try {
                    const data = JSON.parse(line)
                    if (data.request !== adapter.requestToken) return
                    if (data.schema !== 1 || !["resolved", "missing", "ambiguous"].includes(data.status) || !data.sources
                            || (data.status === "resolved" && (!data.target || typeof data.target.name !== "string")))
                        throw new Error("schema")
                    adapter.result = data
                    adapter.state = "done"
                } catch (_) {
                    adapter.result = null
                    adapter.state = "error"
                }
                adapter.accepting = false
                adapter.deadline.stop()
            }
        }
        stderr: SplitParser { onRead: line => {} }
        onExited: (code, status) => {
            adapter.deadline.stop()
            const token = adapter.requestToken
            Qt.callLater(() => {
                if (adapter.autoPending && adapter.active && !adapter.busy) adapter.settle.restart()
                if (token === adapter.requestToken && adapter.accepting && !adapter.worker.running && adapter.active && adapter.requestedKey === adapter.sourceKey) {
                    adapter.accepting = false
                    adapter.result = null
                    adapter.state = "error"
                }
            })
        }
    }
}

import QtQuick
import Quickshell
import qs.plugins.devices.runtime as DevicePlugin
import "studio" as Studio
import "studio/StudioPalette.js" as Palette

// Native regression: the real singleton and M03 Loader. Active mode is run
// only by the isolated launcher with a non-hardware python3 double.
ShellRoot {
    id: root
    readonly property var runtime: DevicePlugin.DeviceRuntime.instance
    readonly property bool lab: !!Quickshell.env("EDGE_LAB")
    property bool activated: false
    property int phase: 0
    property int firstRequest: -1
    property int initialRevision: 0
    function fail(reason) {
        console.error("DEVICES_RUNTIME_CHECK_FAILED: " + reason)
        Qt.quit()
    }
    function findItem(item, name) {
        if (item.objectName === name) return item
        for (const child of item.children) {
            const found = findItem(child, name)
            if (found) return found
        }
        return null
    }
    function pass() {
        console.log("DEVICES_RUNTIME_CHECK_OK")
        Qt.quit()
    }
    Component.onCompleted: {
        if (!lab && Quickshell.env("EDGE_DEVICES_RUNTIME_TEST") !== "1") {
            fail("isolated launcher required")
            return
        }
        if (!runtime || typeof runtime.startup !== "function") {
            fail("shell singleton API")
            return
        }
        runtime.startup()
        if (lab) {
            runtime.revision = 42
            activated = true
        } else if (!runtime.available || !runtime.started) {
            fail("startup did not activate service")
        }
    }

    FloatingWindow {
        visible: root.activated
        implicitWidth: 900
        implicitHeight: 600
        Studio.StudioTabHost {
            id: host
            anchors.fill: parent
            definition: ({id:"devices", title:"Devices", path:"plugins/devices/StudioPage.qml"})
            colors: Palette.fallback
            selected: root.activated
            windowVisible: root.activated
        }
    }

    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: {
            const runtime = root.runtime
            const view = host.view
            if (!runtime) return
            if (!root.lab && root.phase === 0) {
                if (view) { root.fail("page loaded before startup scan"); return }
                if (runtime.scanState !== "done" || runtime.scanBusy) return
                if (!runtime.result) { root.fail("startup result missing"); return }
                root.firstRequest = runtime.result.request
                root.initialRevision = runtime.revision
                root.phase = 1
                root.activated = true
                return
            }
            if (!view) return
            if (!view.runtimeReady) { root.fail("page singleton API"); return }
            if (view.deviceRuntime !== runtime) { root.fail("distinct QObject instances"); return }
            if (!Array.isArray(view.screens) || view.probeState !== runtime.scanState
                    || view.probeBusy !== (runtime.scanBusy || runtime.writing)
                    || JSON.stringify(view.probeResult) !== JSON.stringify(runtime.result)) {
                root.fail("snapshot bindings"); return
            }
            if (root.lab) {
                if (view.deviceRuntime.revision !== 42) { root.fail("revision not shared"); return }
                const button = root.findItem(view, "scanDevices")
                if (!button || button.enabled || view.probeState !== "idle" || runtime.available || runtime.started
                        || view.scanAvailable || runtime.scan() !== false || view.requestScan() !== false) {
                    root.fail("Lab isolation"); return
                }
                root.pass()
                return
            }
            if (root.phase === 1) {
                const button = root.findItem(view, "scanDevices")
                if (!button || !button.enabled || !view.scanAvailable || !view.enabled) {
                    root.fail("manual scan refused"); return
                }
                button.clicked()
                if (runtime.revision !== root.initialRevision + 1) {
                    root.fail("manual scan did not reach service"); return
                }
                root.phase = 2
            } else if (root.phase === 2 && runtime.scanState === "done" && !runtime.scanBusy) {
                if (!runtime.result || runtime.result.request === root.firstRequest) {
                    root.fail("manual result not refreshed"); return
                }
                root.phase = 3
                root.activated = false
            } else if (root.phase === 3) {
                if (view.requestScan() !== false) { root.fail("hidden page accepted scan"); return }
                root.phase = 4
                root.activated = true
                settle.restart()
            }
        }
    }
    Timer {
        id: settle
        interval: 500
        onTriggered: {
            if (root.runtime.scanBusy || root.runtime.scanState !== "done"
                    || root.runtime.revision !== root.initialRevision + 1) {
                root.fail("reopening restarted service")
            } else root.pass()
        }
    }
    Timer {
        interval: 8000
        running: true
        onTriggered: root.fail("timeout phase " + root.phase)
    }
}

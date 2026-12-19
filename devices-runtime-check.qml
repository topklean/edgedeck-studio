import QtQuick
import Quickshell
import "plugins/devices" as DevicePlugin
import "studio" as Studio
import "studio/StudioPalette.js" as Palette

// Native regression: same import as shell.qml, same dynamic Loader as Studio.
// Run only with EDGE_LAB set: never start a physical probe or command.
ShellRoot {
    id: root
    property bool activated: false
    Component.onCompleted: {
        if (!Quickshell.env("EDGE_LAB")) {
            console.error("DEVICES_RUNTIME_CHECK_FAILED: lab required")
            Qt.quit()
            return
        }
        DevicePlugin.DeviceRuntime.startup()
        DevicePlugin.DeviceRuntime.revision = 42
        activated = true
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
        Timer {
            interval: 100
            running: !!host.view
            onTriggered: {
                const view = host.view
                const runtime = DevicePlugin.DeviceRuntime
                if (!view.runtimeReady || view.deviceRuntime !== runtime
                        || view.deviceRuntime.revision !== 42
                        || !Array.isArray(view.screens) || view.probeState !== "idle"
                        || runtime.available || runtime.started || view.scanAvailable
                        || runtime.scan() !== false || view.requestScan() !== false) {
                    console.error("DEVICES_RUNTIME_CHECK_FAILED: instance, bindings or lab isolation")
                } else {
                    console.log("DEVICES_RUNTIME_CHECK_OK")
                }
                Qt.quit()
            }
        }
        Timer {
            interval: 5000
            running: !host.view
            onTriggered: {
                console.error("DEVICES_RUNTIME_CHECK_FAILED: page not loaded")
                Qt.quit()
            }
        }
    }
}

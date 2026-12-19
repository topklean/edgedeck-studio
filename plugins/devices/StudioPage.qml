import QtQuick
import Quickshell
import "Devices.js" as Devices
import "../../core/DeckTarget.js" as Targets

// Native read-only inputs. Neither the host nor the shell is a dependency.
DevicesView {
    id: nativePage
    probeResult: probe.result
    probeState: probe.state
    probeBusy: probe.busy
    property bool scanReady: false
    Component.onCompleted: scanReady = true
    onScanRevisionChanged: {
        if (scanReady) {
            const revision = scanRevision
            Qt.callLater(() => { if (nativePage.scanRevision === revision) probe.start() })
        }
    }
    DeviceProbe {
        id: probe
        active: nativePage.enabled
        sourceKey: Devices.scanKey(nativePage.screens)
        // The Lab mounts a contribution against fixtures, not the real display.
        automatic: !Quickshell.env("EDGE_LAB")
        qtEdgeName: {
            const qt = Devices.identifyEdge(nativePage.screens, Targets.resolveDeck)
            return qt.target && /^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$/.test(qt.target.name) ? qt.target.name : ""
        }
    }
    configuredOutput: Quickshell.env("EDGE_OUTPUT") || "DP-3"
    configuredStudio: Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1"
    // The revision is a binding dependency for a manual refresh. Qt also
    // updates the binding when the connected screens or their properties change.
    screens: readNativeScreens(scanRevision)

    function readNativeScreens(revision) {
        const snapshots = []
        if (!studioContext.active || !studioContext.windowVisible) return snapshots
        for (const screen of Quickshell.screens)
            snapshots.push(screen ? {name: screen.name, width: screen.width, height: screen.height,
                                     model: screen.model, serialNumber: screen.serialNumber,
                                     scale: screen.devicePixelRatio, density: screen.physicalPixelDensity,
                                     x: screen.x, y: screen.y} : null)
        return snapshots
    }
}

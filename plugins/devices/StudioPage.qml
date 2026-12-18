import QtQuick
import Quickshell

// Native read-only inputs. Neither the host nor the shell is a dependency.
DevicesView {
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
                                     scale: screen.devicePixelRatio, density: screen.physicalPixelDensity} : null)
        return snapshots
    }
}

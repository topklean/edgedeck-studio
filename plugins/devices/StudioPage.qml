import QtQuick
import Quickshell
import "Devices.js" as Devices

// View consumes the single shell-lifetime service; the Lab never activates it.
DevicesView {
    id: nativePage
    screens: DeviceRuntime.screens
    probeResult: DeviceRuntime.result
    probeState: DeviceRuntime.scanState
    probeBusy: DeviceRuntime.scanBusy || DeviceRuntime.writing
    writeState: DeviceRuntime.writeState
    realAvailable: DeviceRuntime.available
    applyReal: (kind, value, code) => DeviceRuntime.apply(kind, value, code)
    decideReal: keep => DeviceRuntime.decide(keep)
    onScanRevisionChanged: if (enabled) DeviceRuntime.scan()
    onEnabledChanged: if (!enabled) DeviceRuntime.cancel()
    onWriteStateChanged: if (!enabled && writeState === "confirm") DeviceRuntime.cancel()
    configuredOutput: Quickshell.env("EDGE_OUTPUT") || "DP-3"
    configuredStudio: Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1"
}

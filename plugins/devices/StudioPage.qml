import QtQuick
import Quickshell
import qs.plugins.devices as DevicePlugin

// Use the same named module as the shell, regardless of the Loader URL.
DevicePlugin.DevicesView {
    id: nativePage
    readonly property var deviceRuntime: DevicePlugin.DeviceRuntime.instance
    readonly property bool runtimeReady: !!deviceRuntime
        && typeof deviceRuntime.scan === "function" && typeof deviceRuntime.apply === "function"
        && typeof deviceRuntime.decide === "function" && typeof deviceRuntime.cancel === "function"
    screens: runtimeReady ? deviceRuntime.screens : []
    probeResult: runtimeReady ? deviceRuntime.result : null
    probeState: runtimeReady ? deviceRuntime.scanState : "unavailable"
    probeBusy: runtimeReady && (deviceRuntime.scanBusy || deviceRuntime.writing)
    writeState: runtimeReady ? deviceRuntime.writeState : "idle"
    realAvailable: runtimeReady && deviceRuntime.available
    scanAvailable: realAvailable
    applyReal: (kind, value, code) => realAvailable && deviceRuntime.apply(kind, value, code)
    decideReal: keep => runtimeReady && deviceRuntime.decide(keep)
    onScanRevisionChanged: if (enabled && scanAvailable) deviceRuntime.scan()
    onEnabledChanged: if (!enabled && runtimeReady) deviceRuntime.cancel()
    onWriteStateChanged: if (!enabled && runtimeReady && writeState === "confirm") deviceRuntime.cancel()
    configuredOutput: Quickshell.env("EDGE_OUTPUT") || "DP-3"
    configuredStudio: Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1"
}

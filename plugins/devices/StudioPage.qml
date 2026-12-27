import QtQuick
import Quickshell
import qs.plugins.devices.runtime as DevicePlugin

// Use the same named module as the shell, regardless of the Loader URL.
DevicesView {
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
    configuredOutput: studioContext && studioContext.launchDeckOutput ? studioContext.launchDeckOutput : (Quickshell.env("EDGE_OUTPUT") || "DP-3")
    activeDeckOutput: studioContext && studioContext.activeDeckOutput ? studioContext.activeDeckOutput : configuredOutput
    configuredStudio: studioContext && studioContext.preferredStudioOutput ? studioContext.preferredStudioOutput : (Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1")
    applyDeckOutputReal: studioContext && typeof studioContext.applyDeckOutput === "function" ? studioContext.applyDeckOutput : null
    displayDecks: studioContext && studioContext.displayDecks ? studioContext.displayDecks : ({})
    profiles: studioContext && Array.isArray(studioContext.profiles) ? studioContext.profiles : []
    activeProfileId: studioContext && studioContext.activeProfileId ? studioContext.activeProfileId : ""
    setDisplayDeckEnabledReal: studioContext && typeof studioContext.setDisplayDeckEnabled === "function" ? studioContext.setDisplayDeckEnabled : null
    setDisplayDeckProfileReal: studioContext && typeof studioContext.setDisplayDeckProfile === "function" ? studioContext.setDisplayDeckProfile : null
    setProfileCanvasGridReal: studioContext && typeof studioContext.setProfileCanvasGrid === "function" ? studioContext.setProfileCanvasGrid : null
    editProfileInStudioReal: studioContext && typeof studioContext.editProfileInStudio === "function" ? studioContext.editProfileInStudio : null
}

import QtQuick
import Quickshell
import "../../core" as Core

// Launched only by scripts/test-store.py with a private copy of the M04 fixture.
ShellRoot {
    id: root
    readonly property string file: Quickshell.env("EDGE_M04_FILE") || ""
    readonly property var contract: ({
        kind: "twitch_favorites", version: 1,
        rules: {density: x => Number.isInteger(x) && x >= 1 && x <= 4 ? x : undefined}
    })
    Core.DashboardStore { id: dashboard; configPath: root.file }
    function check() {
        if (!file || !dashboard.ready) return false
        const first = dashboard.revision
        if (dashboard.setPluginSetting("a", contract, "density", 42) ||
                dashboard.setPluginSetting("missing", contract, "density", 1) ||
                dashboard.revision !== first) return false
        if (Quickshell.env("EDGE_M04_PHASE") === "write") {
            if (dashboard.pluginSetting("a", contract, "density") !== 2 ||
                    dashboard.pluginSetting("b", contract, "density") !== undefined) return false
            if (!dashboard.setPluginSetting("a", contract, "density", 4) ||
                    !dashboard.setPluginSetting("b", contract, "density", 1) ||
                    dashboard.revision !== first + 2) return false
        }
        return dashboard.pluginSetting("a", contract, "density") === 4 &&
               dashboard.pluginSetting("b", contract, "density") === 1
    }
    Component.onCompleted: Qt.callLater(function() {
        if (root.check()) console.log("M04_STORE_OK")
        Qt.quit()
    })
}

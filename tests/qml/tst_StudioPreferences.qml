import QtQuick
import QtTest
import QtCore as Core
import "../../studio" as Studio

Item {
    id: testRoot
    Component {
        id: prefsComponent
        Studio.StudioPreferences {}
    }
    TestCase {
        name: "StudioPreferencesRuntime"
        function test_ini_roundtrip() {
            failOnWarning(/Failed to initialize QSettings|application identifiers have not been set/)
            const base = decodeURIComponent(String(Core.StandardPaths.writableLocation(Core.StandardPaths.HomeLocation)).replace(/^file:\/\//, ""))
            // Refuse to write outside the private directory of scripts/test-qml.py.
            verify(/\/edge-qml-[^/]+\/home$/.test(base), "Use scripts/test-qml.py components")
            const configPath = base + "/prefs # % é/dashboard.json"
            let prefs = prefsComponent.createObject(testRoot, {configPath: configPath})
            verify(prefs !== null)
            compare(prefs.zoomPercent, 145)
            compare(prefs.zoomWheelModifier, "shift")
            compare(prefs.hoverActionsDelayMs, 2000)
            compare(prefs.canvasGridSize, "half")
            compare(prefs.canvasSnapToGrid, true)
            compare(prefs.inspectorAutoCollapse, false)
            prefs.zoomPercent = 175
            prefs.zoomWheelModifier = "alt"
            prefs.hoverActionsDelayMs = 850
            prefs.canvasGridSize = "double"
            prefs.canvasSnapToGrid = false
            prefs.inspectorAutoCollapse = true
            // QSettings' QML properties are flushed on a delayed timer or destruction.
            wait(650)
            prefs.destroy()
            wait(0)
            prefs = createTemporaryObject(prefsComponent, testRoot, {configPath: configPath})
            verify(prefs !== null)
            compare(prefs.zoomPercent, 175)
            compare(prefs.zoomWheelModifier, "alt")
            compare(prefs.hoverActionsDelayMs, 850)
            compare(prefs.canvasGridSize, "double")
            compare(prefs.canvasSnapToGrid, false)
            compare(prefs.inspectorAutoCollapse, true)
        }
    }
}

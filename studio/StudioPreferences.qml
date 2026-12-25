import QtQuick
import QtCore as Core

// Keep the same INI, category and keys; no application-wide identifiers.
QtObject {
    id: prefs
    required property string configPath
    property alias themeId: settings.themeId
    property alias followDashboardTheme: settings.followDashboardTheme
    property alias zoomPercent: settings.zoomPercent
    property alias zoomWheelModifier: settings.zoomWheelModifier
    property alias hoverActionsDelayMs: settings.hoverActionsDelayMs
    property alias inspectorOnLeft: settings.inspectorOnLeft
    property alias inspectorAutoCollapse: settings.inspectorAutoCollapse
    property alias pageListCollapsed: settings.pageListCollapsed
    property alias canvasGridSize: settings.canvasGridSize
    property alias canvasSnapToGrid: settings.canvasSnapToGrid

    function settingsUrl(path) {
        // The dashboard path is a filesystem path, not an already escaped URL.
        const ini = path.replace(/dashboard\.json$/, "studio.ini")
        const encoded = ini.split("/").map(part => encodeURIComponent(part)).join("/")
        // Relative paths are rooted at the shell directory (launch.sh cwd).
        return ini.startsWith("/") ? "file://" + encoded : Qt.resolvedUrl("../" + encoded)
    }

    readonly property QtObject storage: Core.Settings {
        id: settings
        location: prefs.settingsUrl(prefs.configPath)
        category: "Studio"
        property string themeId: "studio-minimal"
        property bool followDashboardTheme: false
        property int zoomPercent: 125
        property string zoomWheelModifier: "ctrl"
        property int hoverActionsDelayMs: 2000
        property bool inspectorOnLeft: false
        property bool inspectorAutoCollapse: false
        property bool pageListCollapsed: false
        property string canvasGridSize: "half"
        property bool canvasSnapToGrid: true
    }
}

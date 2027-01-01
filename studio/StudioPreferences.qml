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
    property alias inspectorCollapsed: settings.inspectorCollapsed
    property alias inspectorAutoCollapse: settings.inspectorAutoCollapse
    property alias pageListCollapsed: settings.pageListCollapsed
    property alias galleryShowAllProbes: settings.galleryShowAllProbes
    property alias canvasGridSize: settings.canvasGridSize
    property alias headerTabStyle: settings.headerTabStyle
    property alias canvasGridVisible: settings.canvasGridVisible
    property alias canvasSnapToGrid: settings.canvasSnapToGrid
    property alias canvasLivePreview: settings.canvasLivePreview
    property alias catalogCollapsed: settings.catalogCollapsed
    property alias catalogRailCollapsed: settings.catalogRailCollapsed
    property alias catalogCompactMode: settings.catalogCompactMode
    property alias catalogCanvasRatio: settings.catalogCanvasRatio
    property alias deviceBarOrderJson: settings.deviceBarOrderJson

    function settingsUrl(path) {
        if (!path || typeof path !== "string") return ""
        // Both primary dashboard.json and per-display displays/<output>.json share the profile's studio.ini.
        const ini = path.replace(/(?:\/displays\/[^/]+\.json|dashboard\.json)$/, m => m.startsWith("/") ? "/studio.ini" : "studio.ini")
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
        property bool inspectorCollapsed: false
        property bool inspectorAutoCollapse: false
        property bool pageListCollapsed: false
        property bool galleryShowAllProbes: false
        property string canvasGridSize: "half"
        property string headerTabStyle: "label"
        property bool canvasGridVisible: true
        property bool canvasSnapToGrid: true
        property bool canvasLivePreview: true
        property bool catalogCollapsed: false
        property bool catalogRailCollapsed: false
        property bool catalogCompactMode: false
        property real catalogCanvasRatio: 0.43
        property string deviceBarOrderJson: "[]"
    }
}

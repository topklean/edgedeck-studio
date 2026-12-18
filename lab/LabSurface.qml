import QtQuick
import "../design" as Design
import "../widgets" as Widgets
import "../studio" as Studio
import "../studio/StudioTabs.js" as Tabs
import "../studio/StudioPalette.js" as Palette
import "../core/LayoutCatalog.js" as Catalog

Design.EdgeSurface {
    radius: 0
    id: lab
    required property var config
    readonly property bool tab: config.mode === "tab"
    readonly property var theme: Catalog.themes[config.theme ?? 0]
    readonly property var colors: Palette.resolve(config.theme == null ? Palette.colors : theme)
    readonly property var studioThemeScope: tab ? lab : null
    readonly property url baseUrl: Qt.resolvedUrl(config.fixtures ? "../tests/fixtures/" : "../")
    readonly property Item view: mount.item ? mount.item.view : null
    color: tab ? colors.bg : theme.bg

    Loader {
        id: mount
        anchors.fill: parent
        focus: true
        sourceComponent: lab.tab ? page : widget
    }
    Component {
        id: widget
        Widgets.ContributionHost {
            projectRoot: lab.baseUrl
            registry: lab.config.registry
            kind: lab.config.key
            widgetId: "lab-1"
            activePage: true
            preview: lab.config.mode === "preview"
            theme: lab.theme
            snapshots: ({metrics: {cpu: 42, ram: 61},
                         stream: {channel: "lab", title: "Simulation", viewers: 17}})
            // No navigation delegate, persistent store or real service.
        }
    }
    Component {
        id: page
        Studio.StudioTabHost {
            projectRoot: lab.baseUrl
            definition: Tabs.contributions(lab.config.registry).find(t => t.id === lab.config.key) || {}
            colors: lab.colors
            selected: true
            windowVisible: lab.visible
        }
    }
}

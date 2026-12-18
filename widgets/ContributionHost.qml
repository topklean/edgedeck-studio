import QtQuick
import "WidgetContribution.js" as Contributions

Item {
    id: host
    required property var registry
    required property string kind
    required property string widgetId
    required property var theme
    property var settings: ({})
    property var snapshots: ({})
    property bool activePage: false
    property bool preview: false
    property var navigate: null
    property url projectRoot: Qt.resolvedUrl("../")
    readonly property var definition: Contributions.resolveWidget(registry, kind, preview ? "preview" : "deck")
    readonly property var projection: Contributions.widgetContext(definition,
        {kind: kind, wid: widgetId, settings: settings, active: activePage && enabled && visible},
        theme, snapshots)
    readonly property string identity: projection ? JSON.stringify(
        [projectRoot.toString(), definition.path, kind, widgetId, preview]) : ""
    readonly property Item view: loader.item
    clip: true

    Loader {
        id: loader
        anchors.fill: parent
        enabled: !!host.projection && host.projection.active
        property bool initialized: false
        property int generation: 0
        readonly property string target: host.identity
        onTargetChanged: if (initialized) mount()
        Component.onCompleted: {
            initialized = true
            mount()
        }
        function mount() {
            const token = ++generation
            source = ""
            if (!target) return
            const wid = host.widgetId
            function requestPage(delta) {
                if (token !== loader.generation || loader.status !== Loader.Ready ||
                        !loader.enabled || !host.visible || typeof host.navigate !== "function" ||
                        (delta !== 1 && delta !== -1)) return false
                return host.navigate(wid, delta) === true
            }
            // QUrl resolution can omit the trailing slash for a directory.
            setSource(host.projectRoot.toString().replace(/\/?$/, "/") + host.definition.path, {
                widgetContext: Qt.binding(function() {
                    return Object.assign({}, host.projection, {requestPage: requestPage})
                })
            })
        }
    }
    Text {
        anchors.centerIn: parent
        visible: loader.status === Loader.Null || loader.status === Loader.Error
        text: "—"
        color: "gray"
    }
}

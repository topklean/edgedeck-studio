import QtQuick

// One lightweight host per contribution. Keep edits alive after the first visit.
FocusScope {
    id: host
    required property var definition
    required property var colors
    required property bool selected
    required property bool windowVisible
    property real zoom: 1
    property var i18n: null
    property string activeDeckOutput: ""
    property string preferredStudioOutput: ""
    property var activeDisplays: ({})
    property string activeProfileName: ""
    property var setDisplayDeckEnabled: null
    property var setDisplayFullscreen: null
    property var setDisplayGrid: null
    property var setDisplayZoom: null
    property var setDisplayLabel: null
    property var openStreamDeckEditor: null
    property var confirmDelete: null
    property url projectRoot: Qt.resolvedUrl("../")
    readonly property Item view: loader.item
    readonly property bool active: selected && windowVisible && visible && enabled
    visible: selected
    enabled: selected && windowVisible
    clip: true

    Loader {
        id: loader
        anchors.fill: parent
        focus: true
        function openPage() {
            if (!host.active || status !== Loader.Null || !host.definition.path) return
            // QUrl resolution can omit the trailing slash for a directory.
            setSource(host.projectRoot.toString().replace(/\/?$/, "/") + host.definition.path, {
                studioContext: Qt.binding(function() {
                    return {tabId: host.definition.id, colors: Object.assign({}, host.colors),
                            active: host.active, windowVisible: host.windowVisible, zoom: host.zoom,
                            i18n: host.i18n,
                            activeDeckOutput: host.activeDeckOutput,
                            preferredStudioOutput: host.preferredStudioOutput,
                            activeDisplays: host.activeDisplays,
                            activeProfileName: host.activeProfileName,
                            setDisplayDeckEnabled: host.setDisplayDeckEnabled,
                            setDisplayFullscreen: host.setDisplayFullscreen,
                            setDisplayGrid: host.setDisplayGrid,
                            setDisplayZoom: host.setDisplayZoom,
                            setDisplayLabel: host.setDisplayLabel,
                            openStreamDeckEditor: host.openStreamDeckEditor,
                            confirmDelete: host.confirmDelete}
                })
            })
        }
        Component.onCompleted: openPage()
        Connections {
            target: host
            function onActiveChanged() { loader.openPage() }
        }
    }
    Text {
        anchors.centerIn: parent
        visible: !host.definition.path || loader.status === Loader.Error
        text: host.i18n && typeof host.i18n.t === "function"
            ? host.i18n.t("studio.tabHost.unavailable", null, "Onglet indisponible")
            : "Onglet indisponible"
        color: host.colors.text
    }
}

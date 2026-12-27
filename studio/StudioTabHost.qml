import QtQuick

// One lightweight host per contribution. Keep edits alive after the first visit.
FocusScope {
    id: host
    required property var definition
    required property var colors
    required property bool selected
    required property bool windowVisible
    property real zoom: 1
    property string activeDeckOutput: ""
    property string launchDeckOutput: ""
    property string preferredStudioOutput: ""
    property var applyDeckOutput: null
    property var activeDisplays: ({})
    property string activeProfileName: ""
    property string editingDisplayOutput: ""
    property var setDisplayDeckEnabled: null
    property var setDisplayFullscreen: null
    property var setDisplayGrid: null
    property var setDisplayZoom: null
    property var editDisplayInStudio: null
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
                            activeDeckOutput: host.activeDeckOutput,
                            launchDeckOutput: host.launchDeckOutput,
                            preferredStudioOutput: host.preferredStudioOutput,
                            applyDeckOutput: host.applyDeckOutput,
                            activeDisplays: host.activeDisplays,
                            activeProfileName: host.activeProfileName,
                            editingDisplayOutput: host.editingDisplayOutput,
                            setDisplayDeckEnabled: host.setDisplayDeckEnabled,
                            setDisplayFullscreen: host.setDisplayFullscreen,
                            setDisplayGrid: host.setDisplayGrid,
                            setDisplayZoom: host.setDisplayZoom,
                            editDisplayInStudio: host.editDisplayInStudio}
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
        text: "Onglet indisponible"
        color: host.colors.text
    }
}

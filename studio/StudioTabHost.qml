import QtQuick

// One lightweight host per contribution. Keep edits alive after the first visit.
FocusScope {
    id: host
    required property var definition
    required property var colors
    required property bool selected
    required property bool windowVisible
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
            setSource(host.projectRoot.toString() + host.definition.path, {
                studioContext: Qt.binding(function() {
                    return {tabId: host.definition.id, colors: Object.assign({}, host.colors),
                            active: host.active, windowVisible: host.windowVisible}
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

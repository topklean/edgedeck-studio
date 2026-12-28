import QtQuick

// Shared 6-dot (2x3) vertical reorder drag grip used by Deck and Stream Deck page lists.
Item {
    id: grip
    property bool canReorder: true
    property bool active: false
    property bool rowHovered: false
    property color activeColor: "#8552f5"
    property color mutedColor: "#98a2bd"

    width: 20
    opacity: !canReorder ? 0.14
        : active ? 0.92
        : rowHovered ? 0.48 : 0.22
    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }

    Grid {
        anchors.centerIn: parent
        columns: 2
        rowSpacing: 3
        columnSpacing: 3
        Repeater {
            model: 6
            Rectangle {
                width: 2
                height: 2
                radius: 1
                color: grip.active ? grip.activeColor : grip.mutedColor
            }
        }
    }
}

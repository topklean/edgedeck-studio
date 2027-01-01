import QtQuick
import QtQuick.Controls
import "StudioPalette.js" as StudioPalette

// Modern segmented pill tab used across device detail panels.
Button {
    id: tabBtn
    property var colors: StudioPalette.forItem(tabBtn)
    property bool active: false

    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    leftPadding: 14
    rightPadding: 14
    topPadding: 6
    bottomPadding: 6
    implicitHeight: 36

    background: Rectangle {
        radius: 8
        color: tabBtn.down ? tabBtn.colors.pressed
            : tabBtn.active ? tabBtn.colors.selected
            : tabBtn.hovered ? tabBtn.colors.hover
            : "transparent"
        border.width: tabBtn.active ? 1 : 0
        border.color: tabBtn.colors.accent
        Behavior on color { ColorAnimation { duration: 110 } }
    }

    contentItem: Text {
        text: tabBtn.text
        font.pixelSize: 13
        font.bold: tabBtn.active
        color: !tabBtn.enabled ? tabBtn.colors.disabled
            : tabBtn.active ? tabBtn.colors.accentText
            : tabBtn.hovered ? tabBtn.colors.text
            : tabBtn.colors.muted
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
    }

    HoverHandler {
        cursorShape: tabBtn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}

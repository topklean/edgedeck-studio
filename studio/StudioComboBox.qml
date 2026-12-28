import QtQuick
import QtQuick.Controls
import QtQuick.Window
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette

ComboBox {
    id: control
    readonly property var editorColors: StudioPalette.forItem(control)
    // Popup.Item lives in the window overlay, outside the scaled Studio canvas.
    property real popupZoom: 1
    readonly property real menuZoom: Math.max(.75, Math.min(2, Number.isFinite(popupZoom) ? popupZoom : 1))
    property int maxVisibleRows: Tokens.studioAudioMaxRows

    implicitHeight: 36
    font.pixelSize: 14
    leftPadding: 10
    rightPadding: 30

    contentItem: Text {
        text: control.displayText
        font.pixelSize: control.font.pixelSize
        color: control.enabled ? control.editorColors.text : control.editorColors.disabled
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    indicator: Item {
        width: 14
        height: 14
        x: control.width - width - 10
        y: (control.height - height) / 2
        rotation: control.popup.visible ? 180 : 0
        readonly property color arrowInk: !control.enabled ? control.editorColors.disabled
            : (control.popup.visible || control.hovered) ? control.editorColors.text : control.editorColors.muted
        Rectangle { x: 2; y: 6; width: 7; height: 1.5; radius: 1; rotation: 45; color: parent.arrowInk }
        Rectangle { x: 6; y: 6; width: 7; height: 1.5; radius: 1; rotation: -45; color: parent.arrowInk }
    }

    background: StudioControlBackground {
        owner: control
        ink: control.editorColors
        focused: control.activeFocus || control.popup.visible
    }

    delegate: ItemDelegate {
        id: option
        required property int index
        required property var modelData
        width: Math.max(0, menu.availableWidth - menu.scrollWidth)
        implicitHeight: menu.rowHeight
        height: implicitHeight
        padding: Math.round(10 * control.menuZoom)
        hoverEnabled: true
        font.pixelSize: Math.round(control.font.pixelSize * control.menuZoom)
        text: {
            if (control.textRole && modelData && typeof modelData === "object" && modelData[control.textRole] !== undefined)
                return String(modelData[control.textRole])
            return modelData === undefined || modelData === null ? "" : String(modelData)
        }
        highlighted: control.highlightedIndex === index
        readonly property bool chosen: control.currentIndex === index
        contentItem: Item {
            Text {
                anchors { left: parent.left; right: checkmark.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: option.text
                font.pixelSize: option.font.pixelSize
                font.bold: option.chosen
                textFormat: Text.PlainText
                color: option.chosen ? control.editorColors.accentText : control.editorColors.text
                elide: Text.ElideRight
            }
            Text {
                id: checkmark
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: option.chosen ? "✓" : ""
                font.pixelSize: option.font.pixelSize
                font.bold: true
                color: control.editorColors.accentText
            }
        }
        background: Rectangle {
            radius: 6
            color: option.chosen ? control.editorColors.selected
                : option.down ? control.editorColors.pressed
                : (option.hovered || option.highlighted) ? control.editorColors.hover
                : "transparent"
            border.width: option.chosen ? 1 : 0
            border.color: control.editorColors.accent
        }
    }

    popup: Popup {
        id: menu
        popupType: Popup.Item
        readonly property real rowHeight: Math.round(Tokens.studioAudioOptionHeight * control.menuZoom)
        readonly property real scrollWidth: Math.round(8 * control.menuZoom)
        readonly property var hostWindow: control.Window.window
        margins: 6
        padding: 4
        y: control.height + 2
        width: Math.max(0, Math.min(control.width * control.menuZoom, hostWindow ? hostWindow.width - 2 * margins : control.width * control.menuZoom))
        height: Math.max(0, Math.min(rowHeight * Math.min(control.count, control.maxVisibleRows) + Math.max(0, Math.min(control.count, control.maxVisibleRows) - 1) * 2 + 2 * padding,
                                  hostWindow ? hostWindow.height - 2 * margins : rowHeight * control.maxVisibleRows + 2 * padding))
        contentItem: ListView {
            clip: true
            spacing: 2
            model: control.delegateModel
            currentIndex: control.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: menu.scrollWidth
                policy: ScrollBar.AsNeeded
                minimumSize: .14
                contentItem: Rectangle { implicitWidth: menu.scrollWidth; radius: 3; color: control.editorColors.muted; opacity: 0.65 }
                background: Rectangle { radius: 3; color: "transparent" }
            }
        }
        background: Rectangle {
            radius: 8
            color: control.editorColors.panel
            border.width: 1
            border.color: control.editorColors.accent
        }
    }
}

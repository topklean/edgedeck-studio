import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Reusable inline title + edit-pencil component used in device cards and hardware headers.
Item {
    id: root
    property var colors: StudioPalette.fallback
    property string displayText: ""
    property string editValue: ""
    property string placeholderText: ""
    property color textColor: colors.text
    property int fontPixelSize: 13
    property bool fontBold: true
    property int maxLength: 48
    property bool canEdit: true
    property bool editing: false
    property string titleObjectName: ""
    property string editButtonObjectName: ""
    property string editTip: "Renommer"
    property string saveTip: "Enregistrer"
    property string cancelTip: "Annuler"

    signal committed(string newText)

    Layout.fillWidth: true
    implicitWidth: editing ? editRow.implicitWidth : viewRow.implicitWidth
    implicitHeight: Math.max(editing ? editRow.implicitHeight : viewRow.implicitHeight, fontPixelSize >= 18 ? 34 : 26)

    function startEdit() {
        if (!canEdit) return
        editor.text = editValue !== "" ? editValue : displayText
        editing = true
        Qt.callLater(function() {
            editor.forceActiveFocus()
            editor.selectAll()
        })
    }

    function cancelEdit() {
        editing = false
    }

    function commitEdit() {
        const nextVal = editor.text.trim()
        editing = false
        committed(nextVal)
    }

    onDisplayTextChanged: {
        if (!editing) editor.text = editValue !== "" ? editValue : displayText
    }

    RowLayout {
        id: viewRow
        anchors.fill: parent
        visible: !root.editing
        spacing: 6

        Text {
            id: titleText
            objectName: root.titleObjectName
            Layout.fillWidth: false
            Layout.maximumWidth: Math.max(40, viewRow.width - (editBtn.visible ? (editBtn.implicitWidth + viewRow.spacing) : 0))
            text: root.displayText
            font.pixelSize: root.fontPixelSize
            font.bold: root.fontBold
            color: root.textColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Button {
            id: editBtn
            objectName: root.editButtonObjectName
            visible: root.canEdit
            readonly property int btnSize: root.fontPixelSize >= 18 ? 28 : 22
            Layout.preferredWidth: btnSize
            Layout.preferredHeight: btnSize
            implicitWidth: btnSize
            implicitHeight: btnSize
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: root.editTip
            onClicked: root.startEdit()
            background: Rectangle {
                radius: 6
                color: editBtn.down ? root.colors.pressed
                    : editBtn.hovered ? root.colors.hover : "transparent"
                border.width: editBtn.hovered ? 1 : 0
                border.color: root.colors.border
            }
            contentItem: Item {
                Image {
                    anchors.centerIn: parent
                    width: root.fontPixelSize >= 18 ? 14 : 12
                    height: width
                    source: Qt.resolvedUrl("icons/actions/edit.svg")
                    sourceSize.width: width
                    sourceSize.height: height
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: editBtn.hovered ? root.colors.accentText : root.colors.muted
                        autoPaddingEnabled: false
                    }
                }
            }
            ToolTip.visible: editBtn.hovered
            ToolTip.delay: 350
            ToolTip.text: root.editTip
        }

        Item { Layout.fillWidth: true }
    }

    RowLayout {
        id: editRow
        anchors.fill: parent
        visible: root.editing
        spacing: 4

        TextField {
            id: editor
            Layout.fillWidth: true
            Layout.maximumWidth: root.fontPixelSize >= 18 ? 360 : 260
            implicitHeight: root.fontPixelSize >= 18 ? 34 : 26
            font.pixelSize: root.fontPixelSize >= 18 ? 14 : 12
            color: root.colors.text
            placeholderTextColor: root.colors.muted
            selectionColor: root.colors.accent
            selectedTextColor: root.colors.onAccent
            placeholderText: root.placeholderText
            maximumLength: root.maxLength
            selectByMouse: true
            leftPadding: 8
            rightPadding: 8
            background: StudioControlBackground {
                owner: editor
                ink: root.colors
                down: false
                focused: editor.activeFocus
                radius: 6
            }
            Keys.onReturnPressed: root.commitEdit()
            Keys.onEnterPressed: root.commitEdit()
            Keys.onEscapePressed: root.cancelEdit()
        }

        Button {
            id: saveBtn
            readonly property int btnSize: root.fontPixelSize >= 18 ? 30 : 24
            Layout.preferredWidth: btnSize
            Layout.preferredHeight: btnSize
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: root.saveTip
            onClicked: root.commitEdit()
            background: Rectangle {
                radius: 6
                color: saveBtn.down ? root.colors.pressed
                    : saveBtn.hovered ? root.colors.selected : root.colors.panel
                border.width: 1
                border.color: root.colors.accent
            }
            contentItem: Text {
                text: "✓"
                color: root.colors.accentText
                font.pixelSize: 13
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
            }
        }

        Button {
            id: cancelBtn
            readonly property int btnSize: root.fontPixelSize >= 18 ? 30 : 24
            Layout.preferredWidth: btnSize
            Layout.preferredHeight: btnSize
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: root.cancelTip
            onClicked: root.cancelEdit()
            background: Rectangle {
                radius: 6
                color: cancelBtn.down ? root.colors.pressed
                    : cancelBtn.hovered ? root.colors.hover : root.colors.panel
                border.width: 1
                border.color: root.colors.border
            }
            contentItem: Text {
                text: "×"
                color: root.colors.muted
                font.pixelSize: 14
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
            }
        }

        Item { Layout.fillWidth: true }
    }
}

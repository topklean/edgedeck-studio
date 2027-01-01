import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette
import "ColorPickerLogic.js" as ColorLogic

Popup {
    id: picker
    objectName: "studioColorPickerPopup"
    property var studioThemeScope: null
    property real popupZoom: 1
    readonly property real uiScale: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1))
    readonly property var editorColors: studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(picker)
    property var i18n: null

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    property string title: ""
    property bool allowEmpty: false
    property string resetLabel: ""
    property var quickSwatches: [
        "#63e6e2", "#8552f5", "#b7a0ff", "#56d6a0", "#e5a34d", "#ef7777",
        "#61afef", "#f6e547", "#ff63c8", "#eceff4", "#181b29", "#090e18"
    ]

    property string initialHex: "#63e6e2"
    property real hue: 178
    property real sat: 0.57
    property real val: 0.90
    property string hexText: "#63e6e2"
    property bool _syncingHex: false

    readonly property string currentHex: ColorLogic.hsvToHex(hue, sat, val)
    readonly property string pureHueHex: ColorLogic.hsvToHex(hue, 1, 1)

    signal colorPicked(string hex)
    signal colorCleared()

    function setFromHex(hex) {
        const clean = ColorLogic.normalizeHex(hex)
        if (!clean) return false
        const hsv = ColorLogic.hexToHsv(clean)
        _syncingHex = true
        if (hsv.s > 0.001 && hsv.v > 0.001) hue = hsv.h
        sat = hsv.s
        val = hsv.v
        hexText = clean
        _syncingHex = false
        return true
    }

    function openWithColor(hex, opts) {
        const o = (opts && typeof opts === "object") ? opts : {}
        if (typeof o.title === "string") title = o.title
        if (o.allowEmpty !== undefined) allowEmpty = !!o.allowEmpty
        if (typeof o.resetLabel === "string") resetLabel = o.resetLabel
        if (Array.isArray(o.swatches) && o.swatches.length > 0) quickSwatches = o.swatches.slice()
        const clean = ColorLogic.normalizeHex(hex) || ColorLogic.normalizeHex(o.fallback) || "#63e6e2"
        initialHex = clean
        setFromHex(clean)
        open()
    }

    onCurrentHexChanged: {
        if (!_syncingHex) hexText = currentHex
    }

    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(Math.round(332 * uiScale), Math.max(260, (Overlay.overlay ? Overlay.overlay.width : 332) - 32))
    padding: 0
    z: 10050

    Overlay.modal: Rectangle {
        color: "#70000000"
    }

    background: Rectangle {
        radius: Math.max(10, Math.round(12 * picker.uiScale))
        color: picker.editorColors.panel
        border.width: 1
        border.color: picker.editorColors.accent
    }

    contentItem: ColumnLayout {
        anchors.margins: Math.round(14 * picker.uiScale)
        spacing: Math.round(10 * picker.uiScale)

        Item {
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(14 * picker.uiScale)
            Layout.rightMargin: Math.round(14 * picker.uiScale)
            Layout.topMargin: Math.round(12 * picker.uiScale)
            implicitHeight: Math.round(32 * picker.uiScale)
            StudioDialogDragHandle {
                anchors.fill: parent
                dialog: picker
            }
            RowLayout {
                anchors.fill: parent
                spacing: Math.round(8 * picker.uiScale)
                Text {
                    Layout.fillWidth: true
                    text: picker.title || picker.tr("studio.colorPicker.title", null, "Sélecteur de couleur")
                    font.pixelSize: Math.round(15 * picker.uiScale)
                    font.bold: true
                    color: picker.editorColors.text
                    elide: Text.ElideRight
                }
                StudioButton {
                    text: "✕"
                    implicitWidth: Math.round(30 * picker.uiScale)
                    implicitHeight: Math.round(30 * picker.uiScale)
                    leftPadding: 4
                    rightPadding: 4
                    onClicked: picker.close()
                }
            }
        }

        // Saturation / Value 2D pad
        Item {
            id: svPad
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(14 * picker.uiScale)
            Layout.rightMargin: Math.round(14 * picker.uiScale)
            Layout.preferredHeight: Math.round(168 * picker.uiScale)

            Rectangle {
                anchors.fill: parent
                radius: 8
                color: picker.pureHueHex
                border.width: 1
                border.color: picker.editorColors.border
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 7
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ffffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 7
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: "#00000000" }
                    GradientStop { position: 1.0; color: "#ff000000" }
                }
            }

            Rectangle {
                width: Math.round(14 * picker.uiScale)
                height: width
                radius: width / 2
                x: Math.round(picker.sat * svPad.width - width / 2)
                y: Math.round((1 - picker.val) * svPad.height - height / 2)
                color: picker.currentHex
                border.width: 2
                border.color: "#ffffff"
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -1
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: "#80000000"
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                function updateFromPos(mx, my) {
                    if (svPad.width <= 0 || svPad.height <= 0) return
                    picker.sat = ColorLogic.clamp(mx / svPad.width, 0, 1)
                    picker.val = ColorLogic.clamp(1 - (my / svPad.height), 0, 1)
                }
                onPressed: mouse => updateFromPos(mouse.x, mouse.y)
                onPositionChanged: mouse => { if (pressed) updateFromPos(mouse.x, mouse.y) }
            }
        }

        // Hue slider bar
        Item {
            id: hueBar
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(14 * picker.uiScale)
            Layout.rightMargin: Math.round(14 * picker.uiScale)
            Layout.preferredHeight: Math.round(22 * picker.uiScale)

            Rectangle {
                anchors.fill: parent
                radius: 6
                border.width: 1
                border.color: picker.editorColors.border
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.000; color: "#ff0000" }
                    GradientStop { position: 0.167; color: "#ffff00" }
                    GradientStop { position: 0.333; color: "#00ff00" }
                    GradientStop { position: 0.500; color: "#00ffff" }
                    GradientStop { position: 0.667; color: "#0000ff" }
                    GradientStop { position: 0.833; color: "#ff00ff" }
                    GradientStop { position: 1.000; color: "#ff0000" }
                }
            }

            Rectangle {
                width: Math.round(10 * picker.uiScale)
                height: hueBar.height + 4
                y: -2
                x: Math.round((picker.hue / 360) * hueBar.width - width / 2)
                radius: 4
                color: picker.pureHueHex
                border.width: 2
                border.color: "#ffffff"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function updateHue(mx) {
                    if (hueBar.width <= 0) return
                    picker.hue = ColorLogic.clamp(mx / hueBar.width, 0, 1) * 359.9
                }
                onPressed: mouse => updateHue(mouse.x)
                onPositionChanged: mouse => { if (pressed) updateHue(mouse.x) }
            }
        }

        // Before / After + Hex field
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(14 * picker.uiScale)
            Layout.rightMargin: Math.round(14 * picker.uiScale)
            spacing: Math.round(8 * picker.uiScale)

            Rectangle {
                Layout.preferredWidth: Math.round(64 * picker.uiScale)
                Layout.preferredHeight: Math.round(34 * picker.uiScale)
                radius: 6
                border.width: 1
                border.color: picker.editorColors.border
                clip: true
                Row {
                    anchors.fill: parent
                    Rectangle {
                        width: parent.width / 2
                        height: parent.height
                        color: picker.initialHex
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: picker.setFromHex(picker.initialHex)
                        }
                    }
                    Rectangle {
                        width: parent.width / 2
                        height: parent.height
                        color: picker.currentHex
                    }
                }
            }

            TextField {
                id: hexInput
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(34 * picker.uiScale)
                text: picker.hexText
                maximumLength: 7
                font.pixelSize: Math.round(13 * picker.uiScale)
                color: picker.editorColors.text
                placeholderText: "#rrggbb"
                placeholderTextColor: picker.editorColors.muted
                onTextEdited: {
                    const clean = ColorLogic.normalizeHex(text)
                    if (clean) picker.setFromHex(clean)
                }
                onEditingFinished: {
                    const clean = ColorLogic.normalizeHex(text)
                    if (clean) picker.setFromHex(clean)
                    else text = picker.currentHex
                }
                background: StudioControlBackground {
                    owner: hexInput
                    ink: picker.editorColors
                    radius: Tokens.buttonRadius
                    focused: hexInput.activeFocus
                    down: false
                }
            }
        }

        // Quick swatches
        GridLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(14 * picker.uiScale)
            Layout.rightMargin: Math.round(14 * picker.uiScale)
            columns: 6
            columnSpacing: Math.round(6 * picker.uiScale)
            rowSpacing: Math.round(6 * picker.uiScale)

            Repeater {
                model: picker.quickSwatches
                Rectangle {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(24 * picker.uiScale)
                    radius: 5
                    color: modelData
                    border.width: picker.currentHex.toLowerCase() === modelData.toLowerCase() ? 2 : 1
                    border.color: picker.currentHex.toLowerCase() === modelData.toLowerCase()
                        ? picker.editorColors.text
                        : picker.editorColors.border
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: picker.setFromHex(modelData)
                    }
                }
            }
        }

        // Action buttons
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(14 * picker.uiScale)
            Layout.rightMargin: Math.round(14 * picker.uiScale)
            Layout.bottomMargin: Math.round(12 * picker.uiScale)
            spacing: Math.round(6 * picker.uiScale)

            StudioButton {
                visible: picker.allowEmpty
                text: picker.resetLabel || picker.tr("studio.colorPicker.reset", null, "Thème")
                onClicked: {
                    picker.colorCleared()
                    picker.close()
                }
            }
            Item { Layout.fillWidth: true }
            StudioButton {
                text: picker.tr("studio.colorPicker.cancel", null, "Annuler")
                onClicked: picker.close()
            }
            StudioButton {
                text: picker.tr("studio.colorPicker.apply", null, "Appliquer")
                primary: true
                onClicked: {
                    picker.colorPicked(picker.currentHex)
                    picker.close()
                }
            }
        }
    }
}

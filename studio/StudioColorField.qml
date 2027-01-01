import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette
import "ColorPickerLogic.js" as ColorLogic

// Reusable Studio color swatch + optional hex field + visual HSV picker popup.
RowLayout {
    id: field
    readonly property var editorColors: studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(field)
    property var studioThemeScope: null
    property real popupZoom: 1
    property var i18n: null

    property string value: ""
    property string fallbackColor: "#63e6e2"
    property string pickerTitle: ""
    property string placeholderText: "#rrggbb"
    property string resetLabel: ""
    property bool allowEmpty: true
    property bool showHexInput: true
    property bool showResetButton: false
    property var quickSwatches: []
    property int swatchSize: 26

    signal colorCommitted(string hex)

    readonly property string normalizedValue: ColorLogic.normalizeHex(value)
    readonly property string displayColor: normalizedValue || ColorLogic.normalizeHex(fallbackColor) || "#63e6e2"
    readonly property bool isValid: value === "" || normalizedValue !== ""

    spacing: 6

    Rectangle {
        id: swatchBtn
        Layout.preferredWidth: field.swatchSize
        Layout.preferredHeight: field.swatchSize
        radius: 6
        color: field.displayColor
        border.width: swatchMouse.containsMouse ? 2 : 1
        border.color: !field.isValid ? field.editorColors.danger
            : swatchMouse.containsMouse ? field.editorColors.accent
            : field.editorColors.border

        MouseArea {
            id: swatchMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: field.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                colorPopup.openWithColor(field.normalizedValue || field.displayColor, {
                    title: field.pickerTitle,
                    allowEmpty: field.allowEmpty,
                    resetLabel: field.resetLabel,
                    fallback: field.displayColor,
                    swatches: field.quickSwatches
                })
            }
        }
    }

    TextField {
        id: hexEditor
        visible: field.showHexInput
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(30, field.swatchSize + 4)
        enabled: field.enabled
        text: field.value
        maximumLength: 7
        font.pixelSize: 12
        color: field.isValid ? field.editorColors.text : field.editorColors.danger
        placeholderText: field.placeholderText
        placeholderTextColor: field.editorColors.muted
        onEditingFinished: {
            const trimmed = text.trim()
            if (trimmed === "" && field.allowEmpty) {
                field.colorCommitted("")
                return
            }
            const clean = ColorLogic.normalizeHex(trimmed)
            if (clean) {
                text = clean
                field.colorCommitted(clean)
            } else {
                text = field.value
            }
        }
        Keys.onEscapePressed: text = field.value
        background: StudioControlBackground {
            owner: hexEditor
            ink: field.editorColors
            radius: 6
            focused: hexEditor.activeFocus
            down: false
        }
    }

    StudioButton {
        visible: field.showResetButton && field.allowEmpty && field.value.length > 0
        text: field.resetLabel || "Auto"
        enabled: field.enabled
        leftPadding: 8
        rightPadding: 8
        onClicked: field.colorCommitted("")
    }

    StudioColorPickerPopup {
        id: colorPopup
        studioThemeScope: field.studioThemeScope
        popupZoom: field.popupZoom
        i18n: field.i18n
        onColorPicked: hex => field.colorCommitted(hex)
        onColorCleared: field.colorCommitted("")
    }
}

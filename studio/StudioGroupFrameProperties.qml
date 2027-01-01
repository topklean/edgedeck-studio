import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../widgets/GroupFrame.js" as GroupFrame

StudioFold {
    id: panel
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property bool editable: !!win.selected && win.selected.kind === "group_frame" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? GroupFrame.effective(win.store, win.selected.wid) : GroupFrame.preferences("{}"))
    }
    title: panel.tr("studio.groupFrameProps.fold", null, "Cadre de regroupement")
    expanded: true
    enabled: editable

    function setPreference(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, GroupFrame.contract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.groupFrameProps.bgColor", null, "Couleur de fond") }
    GridLayout {
        Layout.fillWidth: true
        columns: 7
        columnSpacing: 4
        rowSpacing: 4
        Repeater {
            model: GroupFrame.bgSwatches
            Rectangle {
                id: bgSwatch
                required property string modelData
                objectName: "groupFrameBgSwatch-" + modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                Layout.minimumWidth: 16
                radius: 4
                color: modelData
                border.width: panel.prefs.bgColor === modelData ? 2 : 1
                border.color: panel.prefs.bgColor === modelData ? panel.editorColors.accent : panel.editorColors.border
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.setPreference("bgColor", bgSwatch.modelData)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: 6
            color: panel.prefs.bgColor || panel.editorColors.surface
            border.width: bgPickerMouse.containsMouse ? 2 : 1
            border.color: bgPickerMouse.containsMouse ? panel.editorColors.accent : panel.editorColors.border
            MouseArea {
                id: bgPickerMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: panel.editable
                cursorShape: Qt.PointingHandCursor
                onClicked: groupFrameColorPicker.openFor("bgColor", panel.prefs.bgColor, panel.editorColors.surface, panel.tr("studio.groupFrameProps.bgColor", null, "Couleur de fond"), GroupFrame.bgSwatches)
            }
        }
        TextField {
            id: bgHexInput
            objectName: "groupFrameBgInput"
            Layout.fillWidth: true
            placeholderText: panel.tr("studio.groupFrameProps.bgHexPlaceholder", null, "#RRGGBB (défaut : thème)")
            maximumLength: 7
            font.pixelSize: 13
            property string editingWid: ""
            property bool dirty: false
            function restore() { text = panel.prefs.bgColor; dirty = false }
            Component.onCompleted: restore()
            Connections { target: panel; function onPrefsChanged() { if (!bgHexInput.dirty) bgHexInput.restore() } }
            Connections { target: panel.win.store; function onSelectedWidgetChanged() { bgHexInput.restore() } }
            onTextEdited: { editingWid = panel.win.selected ? panel.win.selected.wid : ""; dirty = true }
            onEditingFinished: {
                if (dirty && panel.editable && panel.win.selected && panel.win.selected.wid === editingWid) {
                    const norm = GroupFrame.normalizeHex(text)
                    if (norm !== undefined) panel.setPreference("bgColor", norm)
                }
                restore()
            }
            Keys.onEscapePressed: restore()
            background: StudioControlBackground { owner: bgHexInput; ink: panel.editorColors; down: false; focused: bgHexInput.activeFocus; radius: 4 }
            color: panel.editorColors.text
            placeholderTextColor: panel.editorColors.muted
            selectionColor: panel.editorColors.accent
            selectedTextColor: panel.editorColors.onAccent
        }
        StudioButton {
            text: panel.tr("studio.groupFrameProps.themeButton", null, "Thème")
            enabled: panel.editable && panel.prefs.bgColor.length > 0
            onClicked: panel.setPreference("bgColor", "")
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.groupFrameProps.bgOpacity", null, "Opacité du fond") }
    RowLayout {
        Layout.fillWidth: true
        StudioSlider {
            id: opacitySlider
            objectName: "groupFrameOpacitySlider"
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 5
            snapMode: Slider.SnapAlways
            value: panel.prefs.bgOpacity
            onMoved: panel.setPreference("bgOpacity", Math.round(value))
        }
        Text {
            Layout.minimumWidth: 40
            text: Math.round(opacitySlider.value) + " %"
            color: panel.editorColors.text
            font.pixelSize: 12
            horizontalAlignment: Text.AlignRight
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.groupFrameProps.borderColor", null, "Couleur de bordure") }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Rectangle {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            radius: 4
            color: panel.prefs.borderColor || panel.editorColors.border
            border.width: borderPickerMouse.containsMouse ? 2 : 1
            border.color: borderPickerMouse.containsMouse ? panel.editorColors.accent : panel.editorColors.text
            MouseArea {
                id: borderPickerMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: panel.editable
                cursorShape: Qt.PointingHandCursor
                onClicked: groupFrameColorPicker.openFor("borderColor", panel.prefs.borderColor, panel.editorColors.border, panel.tr("studio.groupFrameProps.borderColor", null, "Couleur de bordure"), ["#40516a", "#63e6e2", "#b7a0ff", "#7de1a2", "#ffbc74", "#ef7777", "#eceff4"])
            }
        }
        Repeater {
            model: ["#40516a", "#63e6e2", "#b7a0ff", "#7de1a2", "#ffbc74", "#ef7777", "#eceff4"]
            Rectangle {
                id: borderSwatch
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                Layout.minimumWidth: 16
                radius: 4
                color: modelData
                border.width: panel.prefs.borderColor === modelData ? 2 : 1
                border.color: panel.prefs.borderColor === modelData ? panel.editorColors.text : panel.editorColors.border
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.setPreference("borderColor", borderSwatch.modelData)
                }
            }
        }
        StudioButton {
            text: panel.tr("studio.groupFrameProps.autoButton", null, "Auto")
            leftPadding: 6
            rightPadding: 6
            enabled: panel.editable && panel.prefs.borderColor.length > 0
            onClicked: panel.setPreference("borderColor", "")
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.groupFrameProps.textColor", null, "Couleur du texte") }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Rectangle {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            radius: 4
            color: panel.prefs.textColor || panel.editorColors.text
            border.width: textPickerMouse.containsMouse ? 2 : 1
            border.color: textPickerMouse.containsMouse ? panel.editorColors.accent : panel.editorColors.border
            MouseArea {
                id: textPickerMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: panel.editable
                cursorShape: Qt.PointingHandCursor
                onClicked: groupFrameColorPicker.openFor("textColor", panel.prefs.textColor, panel.editorColors.text, panel.tr("studio.groupFrameProps.textColor", null, "Couleur du texte"), ["#e2edf9", "#ffffff", "#9baec8", "#63e6e2", "#b7a0ff", "#7de1a2", "#ffbc74"])
            }
        }
        Repeater {
            model: ["#e2edf9", "#ffffff", "#9baec8", "#63e6e2", "#b7a0ff", "#7de1a2", "#ffbc74"]
            Rectangle {
                id: textSwatch
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                Layout.minimumWidth: 16
                radius: 4
                color: modelData
                border.width: panel.prefs.textColor === modelData ? 2 : 1
                border.color: panel.prefs.textColor === modelData ? panel.editorColors.accent : panel.editorColors.border
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.setPreference("textColor", textSwatch.modelData)
                }
            }
        }
        StudioButton {
            text: panel.tr("studio.groupFrameProps.autoButton", null, "Auto")
            leftPadding: 6
            rightPadding: 6
            enabled: panel.editable && panel.prefs.textColor.length > 0
            onClicked: panel.setPreference("textColor", "")
        }
    }

    StudioSmallText {
        theme: panel.editorColors
        text: panel.tr("studio.groupFrameProps.note", null, "Les autres widgets peuvent être placés par-dessus ce cadre pour les regrouper visuellement sur la page.")
    }

    StudioColorPickerPopup {
        id: groupFrameColorPicker
        property string targetKey: ""
        popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
        i18n: panel.i18n
        function openFor(key, current, fallback, label, swatches) {
            targetKey = key
            openWithColor(current, { title: label, fallback: fallback, allowEmpty: true, resetLabel: panel.tr("studio.groupFrameProps.autoButton", null, "Auto"), swatches: swatches })
        }
        onColorPicked: hex => { if (targetKey) panel.setPreference(targetKey, hex) }
        onColorCleared: { if (targetKey) panel.setPreference(targetKey, "") }
    }
}

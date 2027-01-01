import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/ThemeSchema.js" as ThemeSchema
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette

Popup {
    id: dlg
    objectName: "themeEditorDialog"
    property var studioThemeScope: null
    property real popupZoom: 1
    readonly property real uiScale: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1))
    readonly property var editorColors: studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(dlg)
    required property var store
    property var i18n: null

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    property string editingId: ""
    property string draftName: ""
    property string draftAuthor: ""
    property string draftMode: "auto"
    property var draftColors: ({
        bg: "#090e18", panel: "#121c2c", surface: "#192437", border: "#40516a",
        text: "#e2edf9", muted: "#9baec8", accent: "#63e6e2", secondary: "#b7a0ff", black: "#070a10"
    })
    property bool applyOnSave: true
    property string errorText: ""

    signal themeSaved(string themeId)

    readonly property var colorFields: [
        { key: "bg", label: dlg.tr("studio.themes.roleBg", null, "Fond (bg)") },
        { key: "panel", label: dlg.tr("studio.themes.rolePanel", null, "Panneau (panel)") },
        { key: "surface", label: dlg.tr("studio.themes.roleSurface", null, "Surface (surface)") },
        { key: "border", label: dlg.tr("studio.themes.roleBorder", null, "Bordure (border)") },
        { key: "text", label: dlg.tr("studio.themes.roleText", null, "Texte (text)") },
        { key: "muted", label: dlg.tr("studio.themes.roleMuted", null, "Texte discret (muted)") },
        { key: "accent", label: dlg.tr("studio.themes.roleAccent", null, "Accent (accent)") },
        { key: "secondary", label: dlg.tr("studio.themes.roleSecondary", null, "Secondaire (secondary)") },
        { key: "black", label: dlg.tr("studio.themes.roleBlack", null, "Noir profond (black)") }
    ]

    readonly property var modeChoices: [
        { value: "auto", label: dlg.tr("studio.themes.modeAuto", null, "Automatique") },
        { value: "dark", label: dlg.tr("studio.themes.modeDark", null, "Sombre") },
        { value: "light", label: dlg.tr("studio.themes.modeLight", null, "Clair") }
    ]

    readonly property real textContrast: ThemeSchema.contrastRatio(draftColors.text, draftColors.panel)
    readonly property real accentContrast: ThemeSchema.contrastRatio(draftColors.accent, draftColors.panel)

    function openCreate(baseTheme) {
        const src = baseTheme && typeof baseTheme === "object" ? baseTheme : (store && store.theme ? store.theme : {})
        editingId = ""
        draftName = src.name
            ? tr("studio.themes.copyName", { name: src.name }, src.name + " (Copie)")
            : tr("studio.themes.newDefaultName", null, "Mon thème")
        draftAuthor = ""
        draftMode = "auto"
        draftColors = {
            bg: ThemeSchema.normalizeHex(src.bg) || "#090e18",
            panel: ThemeSchema.normalizeHex(src.panel) || "#121c2c",
            surface: ThemeSchema.normalizeHex(src.surface) || "#192437",
            border: ThemeSchema.normalizeHex(src.border) || "#40516a",
            text: ThemeSchema.normalizeHex(src.text) || "#e2edf9",
            muted: ThemeSchema.normalizeHex(src.muted) || "#9baec8",
            accent: ThemeSchema.normalizeHex(src.accent) || "#63e6e2",
            secondary: ThemeSchema.normalizeHex(src.secondary) || "#b7a0ff",
            black: ThemeSchema.normalizeHex(src.black) || "#070a10"
        }
        applyOnSave = true
        errorText = ""
        open()
        Qt.callLater(function() { nameInput.forceActiveFocus() })
    }

    function openEdit(themeObj) {
        if (!themeObj || !themeObj.custom) {
            openCreate(themeObj)
            return
        }
        editingId = themeObj.id || ""
        draftName = themeObj.name || ""
        draftAuthor = themeObj.author || ""
        draftMode = (themeObj.mode === "light" || themeObj.mode === "dark") ? themeObj.mode : "auto"
        draftColors = {
            bg: ThemeSchema.normalizeHex(themeObj.bg) || "#090e18",
            panel: ThemeSchema.normalizeHex(themeObj.panel) || "#121c2c",
            surface: ThemeSchema.normalizeHex(themeObj.surface) || "#192437",
            border: ThemeSchema.normalizeHex(themeObj.border) || "#40516a",
            text: ThemeSchema.normalizeHex(themeObj.text) || "#e2edf9",
            muted: ThemeSchema.normalizeHex(themeObj.muted) || "#9baec8",
            accent: ThemeSchema.normalizeHex(themeObj.accent) || "#63e6e2",
            secondary: ThemeSchema.normalizeHex(themeObj.secondary) || "#b7a0ff",
            black: ThemeSchema.normalizeHex(themeObj.black) || "#070a10"
        }
        applyOnSave = false
        errorText = ""
        open()
        Qt.callLater(function() { nameInput.forceActiveFocus() })
    }

    function updateColor(key, value) {
        const next = Object.assign({}, draftColors)
        next[key] = value
        draftColors = next
        errorText = ""
    }

    function commitSave() {
        if (!store || typeof store.saveCustomTheme !== "function") return
        const payload = {
            id: editingId || undefined,
            name: draftName.trim(),
            author: draftAuthor.trim(),
            mode: draftMode === "auto" ? undefined : draftMode,
            colors: draftColors
        }
        const res = store.saveCustomTheme(payload, editingId)
        if (!res || !res.ok) {
            errorText = (res && res.error) ? res.error : tr("studio.themes.saveFailed", null, "Impossible d’enregistrer le thème.")
            return
        }
        if (applyOnSave && res.theme && res.theme.id && typeof store.setThemeById === "function") {
            store.setThemeById(res.theme.id)
        }
        themeSaved(res.theme ? res.theme.id : "")
        close()
    }

    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    anchors.centerIn: Overlay.overlay
    width: Math.min(Math.round(640 * uiScale), Math.max(420, (Overlay.overlay ? Overlay.overlay.width : 640) - 48))
    height: Math.min(Math.round(620 * uiScale), Math.max(420, (Overlay.overlay ? Overlay.overlay.height : 620) - 48))
    padding: 0

    Overlay.modal: Rectangle {
        color: "#80000000"
    }

    background: Rectangle {
        radius: Math.max(10, Math.round(12 * dlg.uiScale))
        color: dlg.editorColors.panel
        border.width: 1
        border.color: dlg.editorColors.accent
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(16 * dlg.uiScale)
        spacing: Math.round(10 * dlg.uiScale)

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * dlg.uiScale)
            Text {
                Layout.fillWidth: true
                text: dlg.editingId
                    ? dlg.tr("studio.themes.editorEditTitle", null, "Modifier le thème personnalisé")
                    : dlg.tr("studio.themes.editorCreateTitle", null, "Créer un thème personnalisé")
                font.pixelSize: Math.round(17 * dlg.uiScale)
                font.bold: true
                color: dlg.editorColors.text
                elide: Text.ElideRight
            }
            StudioButton {
                text: "✕"
                implicitWidth: Math.round(32 * dlg.uiScale)
                implicitHeight: Math.round(32 * dlg.uiScale)
                onClicked: dlg.close()
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: Math.round(10 * dlg.uiScale)

                // Live preview card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(82 * dlg.uiScale)
                    radius: Tokens.cardRadius
                    color: ThemeSchema.isHexColor(dlg.draftColors.bg) ? dlg.draftColors.bg : dlg.editorColors.bg
                    border.width: 1
                    border.color: ThemeSchema.isHexColor(dlg.draftColors.border) ? dlg.draftColors.border : dlg.editorColors.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(10 * dlg.uiScale)
                        spacing: Math.round(10 * dlg.uiScale)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Tokens.widgetRadius
                            color: ThemeSchema.isHexColor(dlg.draftColors.panel) ? dlg.draftColors.panel : dlg.editorColors.panel
                            border.width: 1
                            border.color: ThemeSchema.isHexColor(dlg.draftColors.border) ? dlg.draftColors.border : dlg.editorColors.border

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(8 * dlg.uiScale)
                                spacing: Math.round(4 * dlg.uiScale)
                                Text {
                                    Layout.fillWidth: true
                                    text: dlg.draftName.trim() || dlg.tr("studio.themes.previewSampleTitle", null, "Aperçu du thème")
                                    font.pixelSize: Math.round(14 * dlg.uiScale)
                                    font.bold: true
                                    color: ThemeSchema.isHexColor(dlg.draftColors.text) ? dlg.draftColors.text : dlg.editorColors.text
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: dlg.tr("studio.themes.previewContrast", {
                                        text: dlg.textContrast.toFixed(1),
                                        accent: dlg.accentContrast.toFixed(1)
                                    }, "Contraste texte : " + dlg.textContrast.toFixed(1) + ":1 · accent : " + dlg.accentContrast.toFixed(1) + ":1")
                                    font.pixelSize: Math.round(11 * dlg.uiScale)
                                    color: ThemeSchema.isHexColor(dlg.draftColors.muted) ? dlg.draftColors.muted : dlg.editorColors.muted
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: Math.round(110 * dlg.uiScale)
                            Layout.fillHeight: true
                            radius: Tokens.buttonRadius
                            color: ThemeSchema.isHexColor(dlg.draftColors.surface) ? dlg.draftColors.surface : dlg.editorColors.surface
                            border.width: 1
                            border.color: ThemeSchema.isHexColor(dlg.draftColors.accent) ? dlg.draftColors.accent : dlg.editorColors.accent

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(4 * dlg.uiScale)
                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: Math.round(64 * dlg.uiScale)
                                    height: Math.round(22 * dlg.uiScale)
                                    radius: 5
                                    color: ThemeSchema.isHexColor(dlg.draftColors.accent) ? dlg.draftColors.accent : dlg.editorColors.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Accent"
                                        font.pixelSize: Math.round(11 * dlg.uiScale)
                                        font.bold: true
                                        color: ThemeSchema.isLightColor(dlg.draftColors.accent) ? "#11111b" : "#ffffff"
                                    }
                                }
                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: Math.round(48 * dlg.uiScale)
                                    height: Math.round(6 * dlg.uiScale)
                                    radius: 3
                                    color: ThemeSchema.isHexColor(dlg.draftColors.secondary) ? dlg.draftColors.secondary : dlg.editorColors.secondary
                                }
                            }
                        }
                    }
                }

                // Name + Author + Mode
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: Math.round(10 * dlg.uiScale)
                    rowSpacing: Math.round(8 * dlg.uiScale)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: dlg.tr("studio.themes.fieldName", null, "Nom du thème")
                            font.pixelSize: Math.round(12 * dlg.uiScale)
                            color: dlg.editorColors.muted
                        }
                        TextField {
                            id: nameInput
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(36 * dlg.uiScale)
                            text: dlg.draftName
                            onTextEdited: { dlg.draftName = text; dlg.errorText = "" }
                            font.pixelSize: Math.round(13 * dlg.uiScale)
                            color: dlg.editorColors.text
                            placeholderText: dlg.tr("studio.themes.fieldNamePlaceholder", null, "Ex. Mon thème néon")
                            placeholderTextColor: dlg.editorColors.muted
                            background: StudioControlBackground {
                                owner: nameInput
                                ink: dlg.editorColors
                                radius: Tokens.buttonRadius
                                focused: nameInput.activeFocus
                                down: false
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: dlg.tr("studio.themes.fieldMode", null, "Mode clair / sombre")
                            font.pixelSize: Math.round(12 * dlg.uiScale)
                            color: dlg.editorColors.muted
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: dlg.modeChoices
                                StudioButton {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(36 * dlg.uiScale)
                                    text: modelData.label
                                    checked: dlg.draftMode === modelData.value
                                    onClicked: dlg.draftMode = modelData.value
                                }
                            }
                        }
                    }
                }

                // Color roles grid
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: Math.round(10 * dlg.uiScale)
                    rowSpacing: Math.round(8 * dlg.uiScale)

                    Repeater {
                        model: dlg.colorFields
                        RowLayout {
                            required property var modelData
                            readonly property string currentHex: dlg.draftColors[modelData.key] || ""
                            readonly property bool validHex: ThemeSchema.isHexColor(currentHex)
                            Layout.fillWidth: true
                            spacing: Math.round(6 * dlg.uiScale)

                            Rectangle {
                                Layout.preferredWidth: Math.round(24 * dlg.uiScale)
                                Layout.preferredHeight: Math.round(24 * dlg.uiScale)
                                radius: 5
                                color: validHex ? currentHex : "transparent"
                                border.width: 1
                                border.color: validHex ? dlg.editorColors.border : dlg.editorColors.danger
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.pixelSize: Math.round(12 * dlg.uiScale)
                                color: dlg.editorColors.text
                                elide: Text.ElideRight
                            }

                            TextField {
                                id: hexField
                                Layout.preferredWidth: Math.round(92 * dlg.uiScale)
                                Layout.preferredHeight: Math.round(32 * dlg.uiScale)
                                text: currentHex
                                maximumLength: 7
                                font.pixelSize: Math.round(12 * dlg.uiScale)
                                color: validHex ? dlg.editorColors.text : dlg.editorColors.danger
                                onTextEdited: dlg.updateColor(modelData.key, text.trim())
                                background: StudioControlBackground {
                                    owner: hexField
                                    ink: dlg.editorColors
                                    radius: 6
                                    focused: hexField.activeFocus
                                    down: false
                                }
                            }
                        }
                    }
                }

                StudioSwitch {
                    Layout.fillWidth: true
                    text: dlg.tr("studio.themes.applyImmediately", null, "Appliquer ce thème au dashboard après l’enregistrement")
                    checked: dlg.applyOnSave
                    onToggled: dlg.applyOnSave = checked
                }

                Text {
                    Layout.fillWidth: true
                    visible: dlg.errorText.length > 0
                    text: dlg.errorText
                    font.pixelSize: Math.round(12 * dlg.uiScale)
                    color: dlg.editorColors.danger
                    wrapMode: Text.WordWrap
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * dlg.uiScale)
            Item { Layout.fillWidth: true }
            StudioButton {
                text: dlg.tr("studio.themes.cancel", null, "Annuler")
                onClicked: dlg.close()
            }
            StudioButton {
                text: dlg.tr("studio.themes.save", null, "Enregistrer")
                primary: true
                onClicked: dlg.commitSave()
            }
        }
    }
}

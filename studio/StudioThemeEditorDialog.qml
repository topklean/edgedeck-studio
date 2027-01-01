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
    property string draftBgGradient: ""
    property var draftSemantic: ({
        success: "#56d6a0", warning: "#e5a34d", danger: "#ef6667", live: "#56d6a0"
    })
    property bool includeCurrentStylePreset: false
    property var existingPreset: null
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

    readonly property var semanticFields: [
        { key: "success", label: dlg.tr("studio.themes.semSuccess", null, "Succès (success)") },
        { key: "warning", label: dlg.tr("studio.themes.semWarning", null, "Avertissement (warning)") },
        { key: "danger", label: dlg.tr("studio.themes.semDanger", null, "Critique (danger)") },
        { key: "live", label: dlg.tr("studio.themes.semLive", null, "En direct (live)") }
    ]

    readonly property var modeChoices: [
        { value: "auto", label: dlg.tr("studio.themes.modeAuto", null, "Automatique") },
        { value: "dark", label: dlg.tr("studio.themes.modeDark", null, "Sombre") },
        { value: "light", label: dlg.tr("studio.themes.modeLight", null, "Clair") }
    ]

    readonly property real textContrast: ThemeSchema.contrastRatio(draftColors.text, draftColors.panel)
    readonly property real accentContrast: ThemeSchema.contrastRatio(draftColors.accent, draftColors.panel)

    function _loadFromSource(src, isEdit) {
        editingId = isEdit ? (src.id || "") : ""
        draftName = isEdit
            ? (src.name || "")
            : (src.name
                ? tr("studio.themes.copyName", { name: src.name }, src.name + " (Copie)")
                : tr("studio.themes.newDefaultName", null, "Mon thème"))
        draftAuthor = isEdit ? (src.author || "") : ""
        draftMode = isEdit && (src.mode === "light" || src.mode === "dark") ? src.mode : "auto"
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
        draftBgGradient = ThemeSchema.normalizeHex(src.bgGradient) || ""
        const sem = ThemeSchema.normalizeSemantic(src.semantic)
        draftSemantic = { success: sem.success, warning: sem.warning, danger: sem.danger, live: sem.live }
        existingPreset = ThemeSchema.normalizePreset(src.preset)
        includeCurrentStylePreset = !!existingPreset
        applyOnSave = !isEdit
        errorText = ""
        open()
        Qt.callLater(function() { nameInput.forceActiveFocus() })
    }

    function openCreate(baseTheme) {
        const src = baseTheme && typeof baseTheme === "object" ? baseTheme : (store && store.theme ? store.theme : {})
        _loadFromSource(src, false)
    }

    function openEdit(themeObj) {
        if (!themeObj || !themeObj.custom) {
            openCreate(themeObj)
            return
        }
        _loadFromSource(themeObj, true)
    }

    function updateColor(key, value) {
        const next = Object.assign({}, draftColors)
        next[key] = value
        draftColors = next
        errorText = ""
    }

    function updateSemantic(key, value) {
        const next = Object.assign({}, draftSemantic)
        next[key] = value
        draftSemantic = next
        errorText = ""
    }

    function _captureStylePreset() {
        if (!includeCurrentStylePreset) return null
        if (existingPreset && editingId) return existingPreset
        const g = store && store.globalSettings ? store.globalSettings : null
        if (!g) return null
        return ThemeSchema.normalizePreset({
            buttonShape: g.buttonShape,
            buttonStyle: g.buttonStyle,
            widgetShape: g.widgetShape,
            widgetStyle: g.widgetStyle,
            widgetOpacity: g.widgetOpacity,
            iconWeight: g.iconWeight,
            sliderHandleStyle: g.sliderHandleStyle
        })
    }

    function commitSave() {
        if (!store || typeof store.saveCustomTheme !== "function") return
        const payload = {
            id: editingId || undefined,
            name: draftName.trim(),
            author: draftAuthor.trim(),
            mode: draftMode === "auto" ? undefined : draftMode,
            colors: draftColors,
            bgGradient: draftBgGradient,
            semantic: draftSemantic,
            preset: _captureStylePreset()
        }
        const res = store.saveCustomTheme(payload, editingId)
        if (!res || !res.ok) {
            errorText = (res && res.error) ? res.error : tr("studio.themes.saveFailed", null, "Impossible d’enregistrer le thème.")
            return
        }
        if (applyOnSave && res.theme && res.theme.id && typeof store.setThemeById === "function") {
            store.setThemeById(res.theme.id, false)
        }
        themeSaved(res.theme ? res.theme.id : "")
        close()
    }

    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(Math.round(660 * uiScale), Math.max(420, (Overlay.overlay ? Overlay.overlay.width : 660) - 48))
    height: Math.min(Math.round(650 * uiScale), Math.max(420, (Overlay.overlay ? Overlay.overlay.height : 650) - 48))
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

        Item {
            Layout.fillWidth: true
            implicitHeight: Math.round(34 * dlg.uiScale)
            StudioDialogDragHandle {
                anchors.fill: parent
                dialog: dlg
            }
            RowLayout {
                anchors.fill: parent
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

                // Live preview card (supports optional bgGradient)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(86 * dlg.uiScale)
                    radius: Tokens.cardRadius
                    color: ThemeSchema.isHexColor(dlg.draftColors.bg) ? dlg.draftColors.bg : dlg.editorColors.bg
                    border.width: 1
                    border.color: ThemeSchema.isHexColor(dlg.draftColors.border) ? dlg.draftColors.border : dlg.editorColors.border
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: Math.max(0, Tokens.cardRadius - 1)
                        visible: ThemeSchema.isHexColor(dlg.draftBgGradient)
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: ThemeSchema.isHexColor(dlg.draftColors.bg) ? dlg.draftColors.bg : dlg.editorColors.bg }
                            GradientStop { position: 1.0; color: ThemeSchema.isHexColor(dlg.draftBgGradient) ? dlg.draftBgGradient : dlg.editorColors.bg }
                        }
                    }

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
                                Row {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 4
                                    Repeater {
                                        model: [dlg.draftSemantic.success, dlg.draftSemantic.warning, dlg.draftSemantic.danger, dlg.draftColors.secondary]
                                        Rectangle {
                                            required property string modelData
                                            width: Math.round(10 * dlg.uiScale)
                                            height: Math.round(6 * dlg.uiScale)
                                            radius: 3
                                            color: ThemeSchema.isHexColor(modelData) ? modelData : dlg.editorColors.accent
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Name + Mode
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

                // Core 9 color roles with visual StudioColorField picker
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: Math.round(10 * dlg.uiScale)
                    rowSpacing: Math.round(8 * dlg.uiScale)

                    Repeater {
                        model: dlg.colorFields
                        ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 3
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.pixelSize: Math.round(12 * dlg.uiScale)
                                color: dlg.editorColors.muted
                                elide: Text.ElideRight
                            }
                            StudioColorField {
                                Layout.fillWidth: true
                                studioThemeScope: dlg.studioThemeScope
                                popupZoom: dlg.popupZoom
                                i18n: dlg.i18n
                                value: dlg.draftColors[modelData.key] || ""
                                fallbackColor: dlg.draftColors[modelData.key] || "#090e18"
                                pickerTitle: modelData.label
                                allowEmpty: false
                                swatchSize: Math.round(26 * dlg.uiScale)
                                onColorCommitted: hex => dlg.updateColor(modelData.key, hex)
                            }
                        }
                    }
                }

                // Themes v2 optional extras (gradient, semantic colors, style preset)
                StudioFold {
                    Layout.fillWidth: true
                    title: dlg.tr("studio.themes.v2ExtrasFold", null, "Options avancées (Dégradé, sémantique & style)")
                    expanded: false

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * dlg.uiScale)

                        Text {
                            Layout.fillWidth: true
                            text: dlg.tr("studio.themes.bgGradientLabel", null, "Couleur de dégradé du fond Deck (optionnelle)")
                            font.pixelSize: Math.round(12 * dlg.uiScale)
                            color: dlg.editorColors.muted
                        }
                        StudioColorField {
                            Layout.fillWidth: true
                            studioThemeScope: dlg.studioThemeScope
                            popupZoom: dlg.popupZoom
                            i18n: dlg.i18n
                            value: dlg.draftBgGradient
                            fallbackColor: dlg.draftColors.bg
                            pickerTitle: dlg.tr("studio.themes.bgGradientLabel", null, "Couleur de dégradé du fond Deck")
                            placeholderText: dlg.tr("studio.themes.bgGradientPlaceholder", null, "Vide = fond uni")
                            allowEmpty: true
                            showResetButton: true
                            resetLabel: dlg.tr("studio.themes.bgGradientReset", null, "Uni")
                            swatchSize: Math.round(26 * dlg.uiScale)
                            onColorCommitted: hex => { dlg.draftBgGradient = hex; dlg.errorText = "" }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Math.round(10 * dlg.uiScale)
                            rowSpacing: Math.round(8 * dlg.uiScale)

                            Repeater {
                                model: dlg.semanticFields
                                ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.pixelSize: Math.round(12 * dlg.uiScale)
                                        color: dlg.editorColors.muted
                                        elide: Text.ElideRight
                                    }
                                    StudioColorField {
                                        Layout.fillWidth: true
                                        studioThemeScope: dlg.studioThemeScope
                                        popupZoom: dlg.popupZoom
                                        i18n: dlg.i18n
                                        value: dlg.draftSemantic[modelData.key] || ""
                                        fallbackColor: dlg.draftSemantic[modelData.key] || "#56d6a0"
                                        pickerTitle: modelData.label
                                        allowEmpty: false
                                        swatchSize: Math.round(26 * dlg.uiScale)
                                        onColorCommitted: hex => dlg.updateSemantic(modelData.key, hex)
                                    }
                                }
                            }
                        }

                        StudioSwitch {
                            Layout.fillWidth: true
                            text: dlg.tr("studio.themes.includeStylePreset", null, "Inclure le style d’apparence actuel (formes, faders, opacité) dans ce thème")
                            checked: dlg.includeCurrentStylePreset
                            onToggled: dlg.includeCurrentStylePreset = checked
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

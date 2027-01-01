import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../modules/streamdeck/StreamDeck.js" as SD
import "../widgets/PluginAction.js" as PluginAction
import "StudioPalette.js" as StudioPalette

// M04 Studio inspector for plugin_action Deck widgets (aligned with Stream Deck inspector:
// Fold 1 = Parameters shown only when needed, Fold 2 = Full Appearance parity).
ColumnLayout {
    id: panel
    Layout.fillWidth: true
    spacing: 8

    required property var win
    readonly property var editorColors: StudioPalette.forItem(panel)
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property bool editable: !!win.selected && win.selected.kind === "plugin_action" && win.store.ready
    readonly property var sdRuntime: win && win.service ? win.service.streamDeckRuntime : null
    readonly property var pluginActions: sdRuntime && Array.isArray(sdRuntime.pluginActions) ? sdRuntime.pluginActions : []
    readonly property var allActions: SD.allActions(pluginActions).filter(a => a.id.indexOf("sd_") !== 0)
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? PluginAction.effective(win.store, win.selected.wid) : PluginAction.preferences("{}"))
    }
    readonly property var curParams: PluginAction.parseParams(prefs.paramsJson)
    readonly property var activeDef: SD.findActionDef(prefs.actionId || "none", pluginActions)
    readonly property bool hasConfiguredAction: !!(prefs.actionId && prefs.actionId !== "none")
    readonly property bool isSharedMacro: prefs.actionId === "macro_run" || prefs.actionId === "macro_switch"
    readonly property var declaredParams: SD.deckActionParams(activeDef)
    readonly property bool hasParams: declaredParams.length > 0 || isSharedMacro
    readonly property var sharedMacrosList: sdRuntime ? (sdRuntime.macrosRevision, sdRuntime.macrosList()) : []

    function setPref(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, PluginAction.contract, key, value)
    }

    function setParam(key, value, labelKey, labelVal) {
        if (!editable) return
        const next = Object.assign({}, curParams)
        next[key] = value
        if (labelKey) next[labelKey] = labelVal !== undefined ? labelVal : ""
        setPref("paramsJson", JSON.stringify(next))
    }

    function normalizeHexInput(raw) {
        const s = String(raw || "").trim()
        if (s === "") return ""
        const withHash = s.indexOf("#") === 0 ? s : ("#" + s)
        return /^#[0-9a-fA-F]{6}$/.test(withHash) ? withHash.toLowerCase() : null
    }

    function baseFileName(path) {
        const s = String(path || "")
        if (!s) return ""
        const idx = s.lastIndexOf("/")
        return idx >= 0 ? s.slice(idx + 1) : s
    }

    function pickImage(fieldName, currentPath) {
        if (!editable || !sdRuntime || typeof sdRuntime.pickImageWithCallback !== "function") return
        const wid = win.selected.wid
        sdRuntime.pickImageWithCallback(currentPath || "", function(chosenPath) {
            if (wid && win && win.store)
                win.store.setPluginSetting(wid, PluginAction.contract, fieldName, chosenPath)
        })
    }

    function optionsForSource(source, stepParams) {
        if (!sdRuntime) return []
        const srcParams = stepParams && typeof stepParams === "object" ? stepParams : curParams
        const wrap = arr => arr.map(v => ({ value: String(v), label: String(v) }))
        if (source === "obs_scenes") return wrap(sdRuntime.obsScenes())
        if (source === "obs_sources") return wrap(sdRuntime.obsSceneSources(String(srcParams.sceneName || "")))
        if (source === "obs_filters") return srcParams.sourceName ? wrap(sdRuntime.obsSourceFilters(String(srcParams.sourceName))) : []
        if (source === "obs_macros") return sdRuntime.obsMacros().map(m => ({ value: m.wid, label: m.title }))
        if (source === "obs_inputs") return wrap(sdRuntime.obsInputs())
        if (source === "obs_collections") return wrap(sdRuntime.obsCollections())
        if (source === "obs_profiles") return wrap(sdRuntime.obsProfiles())
        if (source === "audio_nodes") return sdRuntime.audioNodesList().map(n => ({ value: n.key, label: n.label }))
        if (source === "deck_pages") return sdRuntime.deckPagesList().map(p => ({ value: p.pid, label: p.name }))
        if (source === "profiles") return [{ value: "", label: panel.tr("streamdeck.param.profileNext", null, "Profil suivant (cycle)") }]
            .concat(sdRuntime.profilesList().map(p => ({ value: p.id, label: p.name })))
        if (source === "camera_devices") return [{ value: "", label: panel.tr("camera.param.autoCamera", null, "Caméra active (auto)") }]
            .concat(sdRuntime.cameraDevicesList().map(c => ({ value: c.id, label: c.label })))
        if (source === "camera_presets") return sdRuntime.cameraPresetsList(String(srcParams.cameraId || "")).map(p => ({ value: p.id, label: p.label }))
        return []
    }

    // Fold 1: Action parameters (hidden when widget has no parameters)
    StudioFold {
        objectName: "deckPluginActionParamsFold"
        Layout.fillWidth: true
        visible: panel.hasParams || !panel.hasConfiguredAction
        expanded: true
        enabled: panel.editable
        title: panel.tr("streamdeck.inspector.params", null, "Paramètres")

        StudioFieldLabel { visible: !panel.hasConfiguredAction; theme: panel.editorColors; text: panel.tr("streamdeck.inspector.action", null, "Action") }
        StudioComboBox {
            objectName: "pluginActionCombo"
            visible: !panel.hasConfiguredAction
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            model: panel.allActions.map(a => SD.describeAction(a, panel.i18n).title)
            currentIndex: {
                const idx = panel.allActions.findIndex(a => a.id === (panel.prefs.actionId || "none"))
                return idx >= 0 ? idx : 0
            }
            onActivated: idx => {
                if (idx >= 0 && idx < panel.allActions.length)
                    panel.setPref("actionId", panel.allActions[idx].id)
            }
        }

        StudioMacroEditor {
            visible: panel.isSharedMacro
            macrosList: panel.sharedMacrosList
            pluginActions: panel.pluginActions
            selectedMacroId: String(panel.curParams.macroId || "")
            isSwitch: panel.prefs.actionId === "macro_switch"
            i18n: panel.i18n
            popupZoom: panel.win ? panel.win.uiScale : 1
            optionsProvider: (source, sp) => panel.optionsForSource(source, sp)
            onSelectMacroRequested: (mid, mname) => panel.setParam("macroId", mid, "macroName", mname)
            onCreateMacroRequested: mode => {
                if (!panel.sdRuntime || typeof panel.sdRuntime.createMacro !== "function") return
                const created = panel.sdRuntime.createMacro("", mode)
                if (created && created.id) panel.setParam("macroId", created.id, "macroName", created.name)
            }
            onUpdateMacroRequested: macroObj => {
                if (panel.sdRuntime && typeof panel.sdRuntime.updateMacro === "function")
                    panel.sdRuntime.updateMacro(macroObj)
            }
            onDeleteMacroRequested: mid => {
                if (panel.sdRuntime && typeof panel.sdRuntime.deleteMacro === "function")
                    panel.sdRuntime.deleteMacro(mid)
            }
            onOpenFullEditorRequested: mid => {
                if (panel.win && typeof panel.win.openMacroEditor === "function")
                    panel.win.openMacroEditor(mid)
            }
        }

        Repeater {
            model: panel.declaredParams
            delegate: ColumnLayout {
                id: pRow
                required property var modelData
                Layout.fillWidth: true
                spacing: 4
                readonly property string pKey: String(modelData.key || "")
                readonly property string pLabelKey: String(modelData.labelKey || "")
                readonly property string pType: String(modelData.type || "string")
                readonly property var srcOpts: modelData.source ? panel.optionsForSource(modelData.source) : []
                readonly property var curVal: panel.curParams[pKey] !== undefined
                    ? panel.curParams[pKey]
                    : (modelData.default !== undefined ? modelData.default : (pType === "bool" ? false : (pType === "int" ? 0 : "")))

                StudioFieldLabel { theme: panel.editorColors; text: SD.paramLabel(pRow.modelData, panel.i18n) }

                StudioComboBox {
                    visible: pRow.pType === "string" && pRow.srcOpts.length > 0
                    Layout.fillWidth: true
                    popupZoom: panel.win ? panel.win.uiScale : 1
                    model: pRow.srcOpts.map(o => o.label)
                    currentIndex: Math.max(0, pRow.srcOpts.findIndex(o => o.value === String(pRow.curVal || "")))
                    onActivated: idx => {
                        if (idx >= 0 && idx < pRow.srcOpts.length)
                            panel.setParam(pRow.pKey, pRow.srcOpts[idx].value, pRow.pLabelKey, pRow.srcOpts[idx].value ? pRow.srcOpts[idx].label : "")
                    }
                }

                RowLayout {
                    visible: (pRow.pType === "string" && !pRow.pLabelKey) || pRow.pType === "color"
                    Layout.fillWidth: true
                    spacing: 6
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: panel.editorColors.text
                        placeholderTextColor: panel.editorColors.muted
                        placeholderText: SD.paramPlaceholder(pRow.modelData, panel.i18n)
                        text: String(pRow.curVal || "")
                        background: StudioControlBackground { owner: parent; ink: panel.editorColors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: panel.setParam(pRow.pKey, text.trim())
                    }
                    StudioButton {
                        objectName: "deckAppPickerButton"
                        visible: panel.prefs.actionId === "sys_command" && pRow.pKey === "command" && !!(panel.win && typeof panel.win.openAppPicker === "function")
                        implicitHeight: 34
                        font.pixelSize: 12
                        text: panel.tr("studio.appPicker.button", null, "Applications…")
                        onClicked: {
                            const sel = panel.win ? panel.win.selected : null
                            const targetWid = sel ? sel.wid : ""
                            const st = panel.win ? panel.win.store : null
                            const cols = st && st.canvasCols > 0 ? st.canvasCols : 64
                            const rows = st && st.canvasRows > 0 ? st.canvasRows : 18
                            const btnW = sel && sel.w > 0 ? (sel.w * (2560 / cols)) : 120
                            const btnH = sel && sel.h > 0 ? (sel.h * (720 / rows)) : 120
                            const targetPx = Math.round(Math.min(btnW, btnH) * 0.65)
                            panel.win.openAppPicker({ allowApplyMeta: true, applyNameAndIcon: true, prefer64: false, targetPx: targetPx }, function(app, applyMeta) {
                                if (!app || !app.exec) return
                                panel.setParam("command", String(app.exec))
                                if (applyMeta) {
                                    if (app.name && st && targetWid) {
                                        st.setOption(targetWid, "label", String(app.name))
                                    }
                                    const chosenIcon = String(app.resolvedIconPath || app.iconPath || "")
                                    if (chosenIcon) {
                                        panel.setPref("iconPath", chosenIcon)
                                    }
                                }
                            })
                        }
                    }
                }

                StudioComboBox {
                    visible: pRow.pType === "select" && Array.isArray(pRow.modelData.options)
                    Layout.fillWidth: true
                    popupZoom: panel.win ? panel.win.uiScale : 1
                    readonly property var rawOpts: Array.isArray(pRow.modelData.options) ? pRow.modelData.options : []
                    model: rawOpts.map(o => SD.paramOptionLabel(pRow.pKey, o, panel.i18n))
                    currentIndex: Math.max(0, rawOpts.indexOf(String(pRow.curVal || "")))
                    onActivated: idx => {
                        if (idx >= 0 && idx < rawOpts.length) panel.setParam(pRow.pKey, rawOpts[idx])
                    }
                }

                StudioSwitch {
                    visible: pRow.pType === "bool"
                    checked: !!pRow.curVal
                    onToggled: panel.setParam(pRow.pKey, checked)
                }

                StudioSlider {
                    visible: pRow.pType === "int"
                    Layout.fillWidth: true
                    from: Number.isFinite(pRow.modelData.min) ? pRow.modelData.min : 0
                    to: Number.isFinite(pRow.modelData.max) ? pRow.modelData.max : 100
                    stepSize: 1
                    value: Number(pRow.curVal) || 0
                    onMoved: panel.setParam(pRow.pKey, Math.round(value))
                }
            }
        }
    }

    // Fold 2: Appearance (strict parity with Stream Deck key appearance fold)
    StudioFold {
        objectName: "deckPluginActionAppearanceFold"
        Layout.fillWidth: true
        expanded: true
        enabled: panel.editable
        title: panel.tr("streamdeck.inspector.appearance", null, "Apparence")

        StudioSwitch {
            Layout.fillWidth: true
            text: panel.tr("streamdeck.inspector.hideLabelTooltip", null, "Masquer le titre sur le bouton")
            checked: !!panel.prefs.hideLabel
            onToggled: panel.setPref("hideLabel", checked)
        }

        // Idle background color
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.bgColor", null, "Couleur de fond (inactif)") }
            RowLayout {
                spacing: 6
                Repeater {
                    model: SD.COLOR_SWATCHES
                    delegate: Rectangle {
                        required property string modelData
                        width: 24; height: 24; radius: 6
                        color: modelData || panel.editorColors.surface
                        border.width: (panel.prefs.bgColor || "") === modelData ? 2 : 1
                        border.color: (panel.prefs.bgColor || "") === modelData ? panel.editorColors.accent : panel.editorColors.border
                        Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: panel.editorColors.muted }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.setPref("bgColor", modelData) }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 6
                    color: panel.prefs.bgColor || panel.editorColors.surface
                    border.width: pluginBgPickMouse.containsMouse ? 2 : 1
                    border.color: pluginBgPickMouse.containsMouse ? panel.editorColors.accent : panel.editorColors.border
                    MouseArea {
                        id: pluginBgPickMouse
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: pluginColorPicker.openFor("bgColor", panel.prefs.bgColor || "", panel.editorColors.surface, panel.tr("streamdeck.inspector.bgColor", null, "Couleur de fond (inactif)"))
                    }
                }
                TextField {
                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12; color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                    placeholderText: "#181b29"
                    text: panel.prefs.bgColor || ""
                    background: StudioControlBackground { owner: parent; ink: panel.editorColors; down: false; focused: parent.activeFocus; radius: 7 }
                    onEditingFinished: {
                        const hex = panel.normalizeHexInput(text)
                        if (hex !== null) panel.setPref("bgColor", hex)
                        else text = panel.prefs.bgColor || ""
                    }
                }
            }
        }

        // Active background color
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.activeBgColor", null, "Couleur de fond (actif)") }
            RowLayout {
                spacing: 6
                Repeater {
                    model: SD.ACCENT_SWATCHES
                    delegate: Rectangle {
                        required property string modelData
                        width: 24; height: 24; radius: 6
                        color: modelData || panel.editorColors.accent
                        border.width: (panel.prefs.activeColor || "") === modelData ? 2 : 1
                        border.color: (panel.prefs.activeColor || "") === modelData ? panel.editorColors.text : panel.editorColors.border
                        Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: "#ffffff" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.setPref("activeColor", modelData) }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 6
                    color: panel.prefs.activeColor || panel.editorColors.accent
                    border.width: pluginActPickMouse.containsMouse ? 2 : 1
                    border.color: pluginActPickMouse.containsMouse ? panel.editorColors.accent : panel.editorColors.border
                    MouseArea {
                        id: pluginActPickMouse
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: pluginColorPicker.openFor("activeColor", panel.prefs.activeColor || "", panel.editorColors.accent, panel.tr("streamdeck.inspector.activeBgColor", null, "Couleur de fond (actif)"))
                    }
                }
                TextField {
                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12; color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                    placeholderText: "#8552f5"
                    text: panel.prefs.activeColor || ""
                    background: StudioControlBackground { owner: parent; ink: panel.editorColors; down: false; focused: parent.activeFocus; radius: 7 }
                    onEditingFinished: {
                        const hex = panel.normalizeHexInput(text)
                        if (hex !== null) panel.setPref("activeColor", hex)
                        else text = panel.prefs.activeColor || ""
                    }
                }
            }
        }

        // Idle background image
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.bgImageIdle", null, "Image de fond (inactif)") }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text {
                    Layout.fillWidth: true; font.pixelSize: 12
                    color: panel.prefs.bgImagePath ? panel.editorColors.text : panel.editorColors.muted
                    elide: Text.ElideMiddle; textFormat: Text.PlainText
                    text: panel.prefs.bgImagePath
                        ? panel.baseFileName(panel.prefs.bgImagePath)
                        : panel.tr("streamdeck.inspector.noImage", null, "Aucune")
                }
                StudioButton {
                    implicitHeight: 28; font.pixelSize: 11
                    text: panel.tr("streamdeck.inspector.chooseImage", null, "Choisir…")
                    onClicked: panel.pickImage("bgImagePath", panel.prefs.bgImagePath || "")
                }
                StudioButton {
                    visible: !!panel.prefs.bgImagePath
                    implicitWidth: 28; implicitHeight: 28; text: "×"; font.pixelSize: 12
                    onClicked: panel.setPref("bgImagePath", "")
                }
            }
        }

        // Active background image
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.bgImageActive", null, "Image de fond (actif)") }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text {
                    Layout.fillWidth: true; font.pixelSize: 12
                    color: panel.prefs.activeBgImagePath ? panel.editorColors.text : panel.editorColors.muted
                    elide: Text.ElideMiddle; textFormat: Text.PlainText
                    text: panel.prefs.activeBgImagePath
                        ? panel.baseFileName(panel.prefs.activeBgImagePath)
                        : panel.tr("streamdeck.inspector.sameAsIdle", null, "Identique")
                }
                StudioButton {
                    implicitHeight: 28; font.pixelSize: 11
                    text: panel.tr("streamdeck.inspector.chooseImage", null, "Choisir…")
                    onClicked: panel.pickImage("activeBgImagePath", panel.prefs.activeBgImagePath || panel.prefs.bgImagePath || "")
                }
                StudioButton {
                    visible: !!panel.prefs.activeBgImagePath
                    implicitWidth: 28; implicitHeight: 28; text: "×"; font.pixelSize: 12
                    onClicked: panel.setPref("activeBgImagePath", "")
                }
            }
        }

        // Inner button padding
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                StudioFieldLabel {
                    Layout.fillWidth: true
                    theme: panel.editorColors
                    text: panel.tr("studio.pluginAction.buttonPadding", null, "Marge intérieure du bouton")
                }
                Text {
                    text: String(Math.round(buttonPaddingSlider.value)) + " px"
                    font.pixelSize: 12
                    font.bold: true
                    color: panel.editorColors.accentText
                    textFormat: Text.PlainText
                }
            }
            StudioSlider {
                id: buttonPaddingSlider
                objectName: "pluginActionButtonPaddingSlider"
                Layout.fillWidth: true
                from: 0
                to: 32
                stepSize: 1
                snapMode: Slider.SnapAlways
                enabled: panel.editable
                value: Number.isFinite(Number(panel.prefs.buttonPadding)) ? Number(panel.prefs.buttonPadding) : 10
                onMoved: panel.setPref("buttonPadding", Math.round(value))
            }
        }

        // Idle icon
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.iconIdle", null, "Icône (inactif)") }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                StudioComboBox {
                    Layout.fillWidth: true; popupZoom: panel.win ? panel.win.uiScale : 1
                    model: { void panel.activeLocale; return SD.ICON_PRESETS.map(p => SD.iconPresetLabel(p, panel.i18n)) }
                    currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (panel.prefs.iconPath || "")))
                    onActivated: idx => { if (idx >= 0 && idx < SD.ICON_PRESETS.length) panel.setPref("iconPath", SD.ICON_PRESETS[idx].path) }
                }
                StudioButton {
                    implicitHeight: 34; font.pixelSize: 11
                    text: panel.tr("streamdeck.inspector.chooseFile", null, "Fichier…")
                    onClicked: panel.pickImage("iconPath", panel.prefs.iconPath || "")
                }
            }
            Text {
                visible: !!panel.prefs.iconPath && panel.prefs.iconPath.indexOf("/") === 0
                Layout.fillWidth: true; font.pixelSize: 11; color: panel.editorColors.muted
                elide: Text.ElideMiddle; textFormat: Text.PlainText
                text: panel.baseFileName(panel.prefs.iconPath)
            }
        }

        // Active icon
        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.iconActive", null, "Icône (actif)") }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                StudioComboBox {
                    Layout.fillWidth: true; popupZoom: panel.win ? panel.win.uiScale : 1
                    model: { void panel.activeLocale; return SD.ICON_PRESETS.map((p, i) => i === 0 ? panel.tr("streamdeck.inspector.sameAsIdle", null, "Identique") : SD.iconPresetLabel(p, panel.i18n)) }
                    currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (panel.prefs.activeIconPath || "")))
                    onActivated: idx => { if (idx >= 0 && idx < SD.ICON_PRESETS.length) panel.setPref("activeIconPath", SD.ICON_PRESETS[idx].path) }
                }
                StudioButton {
                    implicitHeight: 34; font.pixelSize: 11
                    text: panel.tr("streamdeck.inspector.chooseFile", null, "Fichier…")
                    onClicked: panel.pickImage("activeIconPath", panel.prefs.activeIconPath || panel.prefs.iconPath || "")
                }
            }
            Text {
                visible: !!panel.prefs.activeIconPath && panel.prefs.activeIconPath.indexOf("/") === 0
                Layout.fillWidth: true; font.pixelSize: 11; color: panel.editorColors.muted
                elide: Text.ElideMiddle; textFormat: Text.PlainText
                text: panel.baseFileName(panel.prefs.activeIconPath)
            }
        }
    }

    StudioColorPickerPopup {
        id: pluginColorPicker
        property string targetKey: ""
        popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
        i18n: panel.i18n
        function openFor(key, current, fallback, label) {
            targetKey = key
            openWithColor(current, { title: label, fallback: fallback, allowEmpty: true, resetLabel: "Auto" })
        }
        onColorPicked: hex => { if (targetKey) panel.setPref(targetKey, hex) }
        onColorCleared: { if (targetKey) panel.setPref(targetKey, "") }
    }
}

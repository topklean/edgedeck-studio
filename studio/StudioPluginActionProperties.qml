import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../modules/streamdeck/StreamDeck.js" as SD
import "../widgets/PluginAction.js" as PluginAction

// M04 Studio inspector for plugin_action Deck widgets (reuses M07 declarative params).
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

    title: hasConfiguredAction && activeDef
        ? (activeDef.labelKey ? panel.tr(activeDef.labelKey, null, activeDef.fallback) : (activeDef.fallback || activeDef.id))
        : panel.tr("studio.pluginAction.fold", null, "Action du bouton (Plugin / M07)")
    enabled: editable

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

    function optionsForSource(source) {
        if (!sdRuntime) return []
        const wrap = arr => arr.map(v => ({ value: String(v), label: String(v) }))
        if (source === "obs_scenes") return wrap(sdRuntime.obsScenes())
        if (source === "obs_sources") return wrap(sdRuntime.obsSceneSources(String(curParams.sceneName || "")))
        if (source === "obs_filters") return curParams.sourceName ? wrap(sdRuntime.obsSourceFilters(String(curParams.sourceName))) : []
        if (source === "obs_macros") return sdRuntime.obsMacros().map(m => ({ value: m.wid, label: m.title }))
        if (source === "obs_inputs") return wrap(sdRuntime.obsInputs())
        if (source === "obs_collections") return wrap(sdRuntime.obsCollections())
        if (source === "obs_profiles") return wrap(sdRuntime.obsProfiles())
        if (source === "audio_nodes") return sdRuntime.audioNodesList().map(n => ({ value: n.key, label: n.label }))
        if (source === "deck_pages") return sdRuntime.deckPagesList().map(p => ({ value: p.pid, label: p.name }))
        if (source === "profiles") return [{ value: "", label: panel.tr("streamdeck.param.profileNext", null, "Profil suivant (cycle)") }]
            .concat(sdRuntime.profilesList().map(p => ({ value: p.id, label: p.name })))
        return []
    }

    StudioFieldLabel { visible: !panel.hasConfiguredAction; theme: panel.editorColors; text: panel.tr("streamdeck.inspector.action", null, "Action") }
    StudioComboBox {
        objectName: "pluginActionCombo"
        visible: !panel.hasConfiguredAction
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        model: panel.allActions.map(a => a.labelKey ? panel.tr(a.labelKey, null, a.fallback) : a.fallback)
        currentIndex: {
            const idx = panel.allActions.findIndex(a => a.id === (panel.prefs.actionId || "none"))
            return idx >= 0 ? idx : 0
        }
        onActivated: idx => {
            if (idx >= 0 && idx < panel.allActions.length)
                panel.setPref("actionId", panel.allActions[idx].id)
        }
    }

    // Declarative parameters for M07 plugin and native Deck actions
    Repeater {
        model: SD.deckActionParams(panel.activeDef)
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

            StudioFieldLabel { theme: panel.editorColors; text: String(pRow.modelData.label || pRow.pKey) }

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

            TextField {
                visible: (pRow.pType === "string" && !pRow.pLabelKey) || pRow.pType === "color"
                Layout.fillWidth: true
                implicitHeight: 34
                font.pixelSize: 13
                color: panel.editorColors.text
                placeholderTextColor: panel.editorColors.muted
                placeholderText: String(pRow.modelData.placeholder || "")
                text: String(pRow.curVal || "")
                background: StudioControlBackground { owner: parent; ink: panel.editorColors; down: false; focused: parent.activeFocus; radius: 8 }
                onEditingFinished: panel.setParam(pRow.pKey, text.trim())
            }

            StudioComboBox {
                visible: pRow.pType === "select" && Array.isArray(pRow.modelData.options)
                Layout.fillWidth: true
                popupZoom: panel.win ? panel.win.uiScale : 1
                model: Array.isArray(pRow.modelData.options) ? pRow.modelData.options : []
                currentIndex: Math.max(0, model.indexOf(String(pRow.curVal || "")))
                onActivated: idx => {
                    if (idx >= 0 && idx < model.length) panel.setParam(pRow.pKey, model[idx])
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

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("streamdeck.inspector.icon", null, "Icône") }
    StudioComboBox {
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        model: SD.ICON_PRESETS.map(p => p.label)
        currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (panel.prefs.iconPath || "")))
        onActivated: idx => {
            if (idx >= 0 && idx < SD.ICON_PRESETS.length)
                panel.setPref("iconPath", SD.ICON_PRESETS[idx].path)
        }
    }
}

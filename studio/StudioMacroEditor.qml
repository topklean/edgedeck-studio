import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/MacroRegistry.js" as MacroReg
import "../modules/streamdeck/StreamDeck.js" as SD
import "StudioPalette.js" as StudioPalette

// Shared inline Macro editor used identically by both Deck and Stream Deck inspectors.
ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 8

    property var macrosList: []
    property var pluginActions: []
    property string selectedMacroId: ""
    property bool isSwitch: false
    property var i18n: null
    property real popupZoom: 1.0
    property var optionsProvider: null

    signal selectMacroRequested(string macroId, string macroName)
    signal createMacroRequested(string mode)
    signal updateMacroRequested(var macroObj)
    signal deleteMacroRequested(string macroId)
    signal openFullEditorRequested(string macroId)

    readonly property var colors: StudioPalette.forItem(root)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    property bool editingStateB: false

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property var filteredMacros: {
        const list = Array.isArray(macrosList) ? macrosList : []
        const wantMode = isSwitch ? "switch" : "sequence"
        return list.filter(m => m && (m.mode === wantMode || (!m.mode && !isSwitch)))
    }
    readonly property var activeMacro: {
        if (!selectedMacroId) return null
        for (let i = 0; i < filteredMacros.length; ++i) {
            if (filteredMacros[i].id === selectedMacroId) return filteredMacros[i]
        }
        return null
    }
    readonly property var candidates: {
        void activeLocale
        return MacroReg.stepCandidates(SD.allActions(pluginActions), i18n)
    }
    readonly property var currentSteps: {
        if (!activeMacro) return []
        return (isSwitch && editingStateB)
            ? (Array.isArray(activeMacro.stepsB) ? activeMacro.stepsB : [])
            : (Array.isArray(activeMacro.steps) ? activeMacro.steps : [])
    }

    function paramsForStepAction(actionType) {
        const sp = MacroReg.specialStepDef(actionType)
        if (sp && Array.isArray(sp.params)) return sp.params
        const def = SD.findActionDef(actionType, pluginActions)
        return SD.stepActionParams(def)
    }

    function commitMacroPatch(patch) {
        if (!activeMacro) return
        const next = Object.assign({}, activeMacro, patch)
        updateMacroRequested(next)
    }

    function commitSteps(nextSteps) {
        if (!activeMacro) return
        const patch = (isSwitch && editingStateB) ? { stepsB: nextSteps } : { steps: nextSteps }
        commitMacroPatch(patch)
    }

    // Macro selector + Create button
    ColumnLayout {
        Layout.fillWidth: true; spacing: 4
        StudioFieldLabel {
            theme: root.colors
            text: root.tr("streamdeck.macro.selectLabel", null, "Macro partagée du profil")
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            StudioComboBox {
                objectName: "sharedMacroSelector"
                Layout.fillWidth: true; popupZoom: root.popupZoom
                enabled: root.filteredMacros.length > 0
                model: root.filteredMacros.length > 0
                    ? root.filteredMacros.map(m => m.name)
                    : [root.tr("streamdeck.macro.noneAvailable", null, "Aucune macro")]
                currentIndex: root.filteredMacros.length > 0
                    ? Math.max(0, root.filteredMacros.findIndex(m => m.id === root.selectedMacroId))
                    : 0
                onActivated: idx => {
                    if (idx >= 0 && idx < root.filteredMacros.length)
                        root.selectMacroRequested(root.filteredMacros[idx].id, root.filteredMacros[idx].name)
                }
            }
            StudioButton {
                objectName: "sharedMacroCreateBtn"
                implicitHeight: 34; font.pixelSize: 12
                text: "+ " + root.tr("streamdeck.macro.newBtn", null, "Nouvelle")
                onClicked: root.createMacroRequested(root.isSwitch ? "switch" : "sequence")
            }
        }
        StudioButton {
            objectName: "sharedMacroOpenFullEditorBtn"
            Layout.fillWidth: true
            implicitHeight: 30; font.pixelSize: 12
            text: root.tr("macroEditor.openInFullEditor", null, "Ouvrir dans l'éditeur de macros ↗")
            onClicked: root.openFullEditorRequested(root.selectedMacroId || "")
        }
    }

    // Selected macro editor
    ColumnLayout {
        visible: root.activeMacro !== null
        Layout.fillWidth: true; spacing: 8

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            TextField {
                objectName: "sharedMacroNameInput"
                Layout.fillWidth: true; implicitHeight: 32; font.pixelSize: 13
                color: root.colors.text; placeholderTextColor: root.colors.muted
                placeholderText: root.tr("streamdeck.macro.namePlaceholder", null, "Nom de la macro…")
                text: root.activeMacro ? root.activeMacro.name : ""
                background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 7 }
                onEditingFinished: {
                    const trimmed = text.trim()
                    if (trimmed && root.activeMacro && trimmed !== root.activeMacro.name) {
                        root.commitMacroPatch({ name: trimmed })
                        root.selectMacroRequested(root.activeMacro.id, trimmed)
                    }
                }
            }
            StudioButton {
                objectName: "sharedMacroDeleteBtn"
                implicitWidth: 32; implicitHeight: 32; text: "×"; font.pixelSize: 13
                onClicked: {
                    if (root.activeMacro) {
                        const delId = root.activeMacro.id
                        root.deleteMacroRequested(delId)
                        root.selectMacroRequested("", "")
                    }
                }
            }
        }

        // Switch state tabs (A / B)
        RowLayout {
            visible: root.isSwitch
            Layout.fillWidth: true; spacing: 4
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                text: root.tr("streamdeck.param.stateA", null, "État A (OFF)")
                highlighted: !root.editingStateB
                onClicked: root.editingStateB = false
            }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                text: root.tr("streamdeck.param.stateB", null, "État B (ON)")
                highlighted: root.editingStateB
                onClicked: root.editingStateB = true
            }
        }

        TextField {
            visible: root.isSwitch
            Layout.fillWidth: true; implicitHeight: 32; font.pixelSize: 12
            color: root.colors.text; placeholderTextColor: root.colors.muted
            placeholderText: root.editingStateB
                ? root.tr("streamdeck.param.labelB", null, "Libellé État B…")
                : root.tr("streamdeck.param.labelA", null, "Libellé État A…")
            text: root.activeMacro ? (root.editingStateB ? (root.activeMacro.labelB || "") : (root.activeMacro.labelA || "")) : ""
            background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 7 }
            onEditingFinished: {
                if (root.editingStateB) root.commitMacroPatch({ labelB: text.trim() })
                else root.commitMacroPatch({ labelA: text.trim() })
            }
        }

        // Quick add buttons (+ Action / + Pause) + live summary (matches ObsMacro ergonomics)
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            StudioButton {
                objectName: "sharedMacroAddStepBtn"
                Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                highlighted: true
                text: "+ " + root.tr("streamdeck.macro.addActionBtn", null, "Action")
                enabled: root.currentSteps.length < MacroReg.MAX_STEPS
                onClicked: {
                    const next = root.currentSteps.slice()
                    next.push({ actionType: "obs_scene", params: {}, delayMs: 0 })
                    root.commitSteps(next)
                }
            }
            StudioButton {
                objectName: "sharedMacroAddDelayBtn"
                Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                text: "+ " + root.tr("streamdeck.macro.addDelayBtn", null, "Pause")
                enabled: root.currentSteps.length < MacroReg.MAX_STEPS
                onClicked: {
                    const next = root.currentSteps.slice()
                    next.push({ actionType: "macro_delay", params: { ms: 1000 }, delayMs: 0 })
                    root.commitSteps(next)
                }
            }
        }

        StudioSmallText {
            theme: root.colors
            text: {
                const n = root.currentSteps.length
                if (n === 0) return root.tr("streamdeck.macro.emptyStepsHint", null, "Ajoute une ou plusieurs actions et des pauses pour construire ta séquence.")
                const base = n > 1
                    ? root.tr("streamdeck.macro.stepsPlural", { count: n }, n + " étapes")
                    : root.tr("streamdeck.macro.stepsSingle", { count: n }, n + " étape")
                const pauseMs = MacroReg.totalDelayMs(root.currentSteps)
                return pauseMs > 0 ? (base + " · " + MacroReg.formatDuration(pauseMs)) : base
            }
        }

        // Steps list
        Repeater {
            model: root.currentSteps
            delegate: Rectangle {
                id: stepCard
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: stepCol.implicitHeight + 16
                radius: 8
                color: root.colors.bg
                border.width: 1
                border.color: root.colors.border

                readonly property var stepParamsSchema: root.paramsForStepAction(modelData.actionType)
                readonly property var stepParams: modelData.params && typeof modelData.params === "object" ? modelData.params : ({})

                function updateStep(patch) {
                    const next = root.currentSteps.slice()
                    next[index] = Object.assign({}, next[index], patch)
                    root.commitSteps(next)
                }

                function updateStepParam(key, val, labelKey, labelVal) {
                    const p = Object.assign({}, stepParams)
                    p[key] = val
                    if (labelKey) p[labelKey] = labelVal !== undefined ? labelVal : ""
                    updateStep({ params: p })
                }

                ColumnLayout {
                    id: stepCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 6

                    // Numbered step summary header (#1 · Action : detail) + reorder/delete
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: {
                                void root.activeLocale
                                return "#" + (stepCard.index + 1) + " · " + MacroReg.stepSummary(stepCard.modelData, root.candidates, root.i18n)
                            }
                            color: root.colors.text
                            font.pixelSize: 12; font.bold: true
                            elide: Text.ElideRight; textFormat: Text.PlainText
                        }
                        StudioButton {
                            implicitWidth: 26; implicitHeight: 28; text: "↑"; font.pixelSize: 11
                            enabled: stepCard.index > 0
                            onClicked: {
                                const next = root.currentSteps.slice()
                                const tmp = next[stepCard.index - 1]
                                next[stepCard.index - 1] = next[stepCard.index]
                                next[stepCard.index] = tmp
                                root.commitSteps(next)
                            }
                        }
                        StudioButton {
                            implicitWidth: 26; implicitHeight: 28; text: "↓"; font.pixelSize: 11
                            enabled: stepCard.index < root.currentSteps.length - 1
                            onClicked: {
                                const next = root.currentSteps.slice()
                                const tmp = next[stepCard.index + 1]
                                next[stepCard.index + 1] = next[stepCard.index]
                                next[stepCard.index] = tmp
                                root.commitSteps(next)
                            }
                        }
                        StudioButton {
                            implicitWidth: 26; implicitHeight: 28; text: "×"; font.pixelSize: 12
                            onClicked: {
                                const next = root.currentSteps.slice()
                                next.splice(stepCard.index, 1)
                                root.commitSteps(next)
                            }
                        }
                    }

                    StudioComboBox {
                        Layout.fillWidth: true; popupZoom: root.popupZoom
                        model: root.candidates.map(c => c.title)
                        currentIndex: Math.max(0, root.candidates.findIndex(c => c.id === stepCard.modelData.actionType))
                        onActivated: idx => {
                            if (idx < 0 || idx >= root.candidates.length) return
                            stepCard.updateStep({ actionType: root.candidates[idx].id, params: {} })
                        }
                    }

                    // Inline parameters for this step
                    Repeater {
                        model: stepCard.stepParamsSchema
                        delegate: ColumnLayout {
                            id: spRow
                            required property var modelData
                            Layout.fillWidth: true; spacing: 3
                            readonly property string pKey: String(modelData.key || "")
                            readonly property string pLabelKey: String(modelData.labelKey || "")
                            readonly property string pType: String(modelData.type || "string")
                            readonly property var srcOpts: (modelData.source && typeof root.optionsProvider === "function")
                                ? root.optionsProvider(modelData.source, stepCard.stepParams) : []
                            readonly property var curVal: stepCard.stepParams[pKey] !== undefined
                                ? stepCard.stepParams[pKey]
                                : (modelData.default !== undefined ? modelData.default : (pType === "bool" ? false : (pType === "int" ? 0 : "")))

                            Text {
                                text: SD.paramLabel(spRow.modelData, root.i18n)
                                font.pixelSize: 11; color: root.colors.muted; textFormat: Text.PlainText
                            }
                            StudioComboBox {
                                visible: spRow.pType === "string" && spRow.srcOpts.length > 0
                                Layout.fillWidth: true; popupZoom: root.popupZoom
                                model: spRow.srcOpts.map(o => o.label)
                                currentIndex: Math.max(0, spRow.srcOpts.findIndex(o => o.value === String(spRow.curVal || "")))
                                onActivated: idx => {
                                    if (idx >= 0 && idx < spRow.srcOpts.length)
                                        stepCard.updateStepParam(spRow.pKey, spRow.srcOpts[idx].value, spRow.pLabelKey, spRow.srcOpts[idx].value ? spRow.srcOpts[idx].label : "")
                                }
                            }
                            TextField {
                                visible: (spRow.pType === "string" && !spRow.pLabelKey) || spRow.pType === "color"
                                Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                                color: root.colors.text; placeholderTextColor: root.colors.muted
                                placeholderText: SD.paramPlaceholder(spRow.modelData, root.i18n)
                                text: String(spRow.curVal || "")
                                background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                onEditingFinished: stepCard.updateStepParam(spRow.pKey, text.trim())
                            }
                            StudioComboBox {
                                visible: spRow.pType === "select" && Array.isArray(spRow.modelData.options)
                                Layout.fillWidth: true; popupZoom: root.popupZoom
                                model: Array.isArray(spRow.modelData.options) ? spRow.modelData.options : []
                                currentIndex: Math.max(0, model.indexOf(String(spRow.curVal || "")))
                                onActivated: idx => {
                                    if (idx >= 0 && idx < model.length) stepCard.updateStepParam(spRow.pKey, model[idx])
                                }
                            }
                            StudioSwitch {
                                visible: spRow.pType === "bool"
                                checked: !!spRow.curVal
                                onToggled: stepCard.updateStepParam(spRow.pKey, checked)
                            }
                            RowLayout {
                                visible: spRow.pType === "int" && spRow.pKey === "ms"
                                Layout.fillWidth: true; spacing: 4
                                Repeater {
                                    model: MacroReg.DELAY_PRESETS
                                    delegate: StudioButton {
                                        required property var modelData
                                        Layout.fillWidth: true; implicitHeight: 26; font.pixelSize: 11
                                        text: modelData.label
                                        highlighted: Number(spRow.curVal) === modelData.ms
                                        onClicked: stepCard.updateStepParam(spRow.pKey, modelData.ms)
                                    }
                                }
                            }
                            TextField {
                                visible: spRow.pType === "int"
                                Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                                color: root.colors.text; placeholderTextColor: root.colors.muted
                                text: String(spRow.curVal)
                                background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                onEditingFinished: {
                                    const lo = Number.isFinite(spRow.modelData.min) ? spRow.modelData.min : 0
                                    const hi = Number.isFinite(spRow.modelData.max) ? spRow.modelData.max : 60000
                                    const v = Math.max(lo, Math.min(hi, Math.round(Number(text) || lo)))
                                    stepCard.updateStepParam(spRow.pKey, v)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

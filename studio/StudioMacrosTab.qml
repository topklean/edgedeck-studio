import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/MacroRegistry.js" as MacroReg
import "../modules/streamdeck/StreamDeck.js" as SD
import "StudioPalette.js" as StudioPalette

// Dedicated 3-column Macro Editor tab in EdgeDeck Studio (Lot 1):
// Left: Macro library | Center: Visual timeline & live test | Right: Step inspector & Action catalog
Item {
    id: root
    required property var win
    readonly property var colors: StudioPalette.forItem(root)
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    readonly property var sdRuntime: (win && win.service && win.service.streamDeckRuntime) ? win.service.streamDeckRuntime : null
    readonly property var fileBrowser: (win && win.service && win.service.fileBrowser) ? win.service.fileBrowser : null
    readonly property real popupZoom: win ? win.uiScale : 1.0

    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    property string selectedMacroId: ""
    property bool editingStateB: false
    property int selectedStepIndex: -1
    property string rightPanelTab: "catalog"   // "inspector" | "catalog"
    property string librarySearch: ""
    property string libraryModeFilter: "all"   // "all" | "sequence" | "switch"
    property string catalogSearch: ""
    property string catalogCategory: "all"
    property string confirmDeleteId: ""
    property int dragFromIndex: -1
    property int dragHoverIndex: -1
    property double liveNowMs: Date.now()

    readonly property var allMacros: sdRuntime ? (sdRuntime.macrosRevision, sdRuntime.macrosList()) : []
    readonly property var pluginActions: sdRuntime && Array.isArray(sdRuntime.pluginActions) ? sdRuntime.pluginActions : []
    readonly property var allCandidates: {
        void activeLocale
        return MacroReg.stepCandidates(SD.allActions(pluginActions), i18n)
    }
    readonly property string macroEngine: sdRuntime ? sdRuntime.macroEngine : "fallback"
    readonly property string runningMacroId: sdRuntime ? (sdRuntime.liveRevision, sdRuntime.runningMacroId) : ""
    readonly property int runningMacroStep: sdRuntime ? (sdRuntime.liveRevision, sdRuntime.runningMacroStep) : 0
    readonly property int runningMacroOrigIndex: sdRuntime ? (sdRuntime.liveRevision, sdRuntime.runningMacroOrigIndex) : -1
    readonly property int runningMacroTotal: sdRuntime ? (sdRuntime.liveRevision, sdRuntime.runningMacroTotal) : 0
    readonly property double runningMacroWaitUntilMs: sdRuntime ? (sdRuntime.liveRevision, sdRuntime.runningMacroWaitUntilMs) : 0
    readonly property bool runningMacroStateB: sdRuntime ? (sdRuntime.liveRevision, sdRuntime.runningMacroStateB) : false
    readonly property bool activeMacroRunning: !!(activeMacro && runningMacroId === activeMacro.id)

    Timer {
        interval: 100
        repeat: true
        running: root.visible && root.runningMacroId !== ""
        onTriggered: root.liveNowMs = Date.now()
    }

    readonly property var filteredMacros: {
        const q = librarySearch.trim().toLowerCase()
        return allMacros.filter(m => {
            if (!m) return false
            if (libraryModeFilter === "sequence" && m.mode === "switch") return false
            if (libraryModeFilter === "switch" && m.mode !== "switch") return false
            if (!q) return true
            const hay = (String(m.name || "") + " " + String(m.description || "") + " " + String(m.category || "")).toLowerCase()
            return hay.indexOf(q) >= 0
        })
    }

    readonly property var activeMacro: {
        if (!selectedMacroId) return null
        for (let i = 0; i < allMacros.length; ++i) {
            if (allMacros[i] && allMacros[i].id === selectedMacroId) return allMacros[i]
        }
        return null
    }

    readonly property var currentSteps: {
        if (!activeMacro) return []
        return (activeMacro.mode === "switch" && editingStateB)
            ? (Array.isArray(activeMacro.stepsB) ? activeMacro.stepsB : [])
            : (Array.isArray(activeMacro.steps) ? activeMacro.steps : [])
    }

    readonly property var selectedStep: {
        if (selectedStepIndex < 0 || selectedStepIndex >= currentSteps.length) return null
        return currentSteps[selectedStepIndex]
    }

    readonly property var filteredCatalog: {
        const q = catalogSearch.trim().toLowerCase()
        return allCandidates.filter(c => {
            if (!c) return false
            if (catalogCategory !== "all" && c.category !== catalogCategory) return false
            if (!q) return true
            return String(c.title || "").toLowerCase().indexOf(q) >= 0
                || String(c.id || "").toLowerCase().indexOf(q) >= 0
        })
    }

    function openMacroById(macroId) {
        confirmDeleteId = ""
        if (macroId) {
            selectedMacroId = String(macroId)
            editingStateB = false
            selectedStepIndex = currentSteps.length > 0 ? 0 : -1
            rightPanelTab = selectedStepIndex >= 0 ? "inspector" : "catalog"
        } else if (!activeMacro && allMacros.length > 0) {
            selectedMacroId = allMacros[0].id
            editingStateB = false
            selectedStepIndex = -1
        }
    }

    onVisibleChanged: {
        if (visible && !activeMacro && allMacros.length > 0) {
            selectedMacroId = allMacros[0].id
            editingStateB = false
            selectedStepIndex = -1
        }
    }

    function commitMacroPatch(patch) {
        if (!activeMacro || !sdRuntime || typeof sdRuntime.updateMacro !== "function") return
        const next = Object.assign({}, activeMacro, patch)
        sdRuntime.updateMacro(next)
    }

    function commitSteps(nextSteps) {
        if (!activeMacro) return
        const patch = (activeMacro.mode === "switch" && editingStateB) ? { stepsB: nextSteps } : { steps: nextSteps }
        commitMacroPatch(patch)
    }

    function createNewMacro(mode) {
        if (!sdRuntime || typeof sdRuntime.createMacro !== "function") return
        const created = sdRuntime.createMacro("", mode === "switch" ? "switch" : "sequence")
        if (created && created.id) {
            selectedMacroId = created.id
            editingStateB = false
            selectedStepIndex = -1
            rightPanelTab = "catalog"
        }
    }

    function duplicateSelectedMacro(macroId) {
        if (!sdRuntime || typeof sdRuntime.duplicateMacro !== "function") return
        const copy = sdRuntime.duplicateMacro(macroId, root.tr("macroEditor.copySuffix", null, "(copie)"))
        if (copy && copy.id) {
            selectedMacroId = copy.id
            editingStateB = false
            selectedStepIndex = -1
        }
    }

    function deleteMacroConfirmed(macroId) {
        if (!sdRuntime || typeof sdRuntime.deleteMacro !== "function") return
        confirmDeleteId = ""
        sdRuntime.deleteMacro(macroId)
        if (selectedMacroId === macroId) {
            selectedMacroId = allMacros.length > 0 ? allMacros[0].id : ""
            selectedStepIndex = -1
        }
    }

    function insertStep(actionType, defaultParams) {
        if (!activeMacro || currentSteps.length >= MacroReg.MAX_STEPS) return
        const next = currentSteps.slice()
        const newStep = {
            actionType: String(actionType || "macro_delay"),
            params: defaultParams ? Object.assign({}, defaultParams) : ({}),
            delayMs: 0,
            enabled: true
        }
        const insertAt = (selectedStepIndex >= 0 && selectedStepIndex < next.length)
            ? (selectedStepIndex + 1) : next.length
        next.splice(insertAt, 0, newStep)
        commitSteps(next)
        selectedStepIndex = insertAt
        rightPanelTab = "inspector"
    }

    function duplicateStep(index) {
        if (!activeMacro || index < 0 || index >= currentSteps.length || currentSteps.length >= MacroReg.MAX_STEPS) return
        const next = currentSteps.slice()
        const clone = JSON.parse(JSON.stringify(next[index]))
        next.splice(index + 1, 0, clone)
        commitSteps(next)
        selectedStepIndex = index + 1
    }

    function moveStep(fromIndex, toIndex) {
        if (!activeMacro || fromIndex === toIndex) return
        if (fromIndex < 0 || toIndex < 0 || fromIndex >= currentSteps.length || toIndex >= currentSteps.length) return
        const next = currentSteps.slice()
        const moved = next.splice(fromIndex, 1)[0]
        next.splice(toIndex, 0, moved)
        commitSteps(next)
        selectedStepIndex = toIndex
    }

    function removeStep(index) {
        if (!activeMacro || index < 0 || index >= currentSteps.length) return
        const next = currentSteps.slice()
        next.splice(index, 1)
        commitSteps(next)
        if (selectedStepIndex === index)
            selectedStepIndex = Math.min(index, next.length - 1)
        else if (selectedStepIndex > index)
            selectedStepIndex -= 1
    }

    function updateStepAt(index, patch) {
        if (!activeMacro || index < 0 || index >= currentSteps.length) return
        const next = currentSteps.slice()
        next[index] = Object.assign({}, next[index], patch)
        commitSteps(next)
    }

    function updateSelectedStepParam(key, val, labelKey, labelVal) {
        if (!selectedStep || selectedStepIndex < 0) return
        const p = Object.assign({}, selectedStep.params && typeof selectedStep.params === "object" ? selectedStep.params : ({}))
        p[key] = val
        if (labelKey) p[labelKey] = labelVal !== undefined ? labelVal : ""
        updateStepAt(selectedStepIndex, { params: p })
    }

    function paramsForStepAction(actionType) {
        const sp = MacroReg.specialStepDef(actionType)
        if (sp && Array.isArray(sp.params)) return sp.params
        const def = SD.findActionDef(actionType, pluginActions)
        return SD.stepActionParams(def)
    }

    function optionsForSource(source, stepParams) {
        if (!sdRuntime) return []
        const srcParams = stepParams && typeof stepParams === "object" ? stepParams : ({})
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
        if (source === "profiles") return [{ value: "", label: root.tr("streamdeck.param.profileNext", null, "Profil suivant (cycle)") }]
            .concat(sdRuntime.profilesList().map(p => ({ value: p.id, label: p.name })))
        if (source === "camera_devices") return [{ value: "", label: root.tr("camera.param.autoCamera", null, "Caméra active (auto)") }]
            .concat(sdRuntime.cameraDevicesList().map(c => ({ value: c.id, label: c.label })))
        if (source === "camera_presets") return sdRuntime.cameraPresetsList(String(srcParams.cameraId || "")).map(p => ({ value: p.id, label: p.label }))
        return []
    }

    function categoryColor(cat) {
        if (cat === "timing") return "#f59e0b"
        if (cat === "obs") return "#6366f1"
        if (cat === "camera") return "#ec4899"
        if (cat === "audio") return "#10b981"
        if (cat === "music") return "#8b5cf6"
        if (cat === "deck") return "#06b6d4"
        if (cat === "sd") return "#3b82f6"
        if (cat === "system") return "#ef4444"
        return "#94a3b8"
    }

    function categoryForAction(actionType) {
        const found = allCandidates.find(c => c && c.id === actionType)
        return found ? found.category : "system"
    }

    function categoryLabel(catId) {
        const found = MacroReg.STEP_CATEGORIES.find(c => c.id === catId)
        return found ? root.tr(found.labelKey, null, found.fallback) : catId
    }

    function browseFileForStepParam(paramKey, currentVal) {
        if (!fileBrowser || typeof fileBrowser.open !== "function") return
        const idx = selectedStepIndex
        const cur = String(currentVal || "")
        const startDir = cur.indexOf("/") === 0 ? cur.slice(0, cur.lastIndexOf("/")) : ""
        fileBrowser.open({
            target: "studio",
            mode: "file",
            title: root.tr("macroEditor.browseFileTitle", null, "Choisir un fichier ou script"),
            contextKey: "macro_step_file",
            startDir: startDir,
            thumbnails: false,
            layout: "list"
        }, function(pickedPath) {
            if (pickedPath && root.selectedStepIndex === idx) {
                root.updateSelectedStepParam(paramKey, String(pickedPath))
            }
        })
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        // =====================================================================
        // COLUMN 1: MACRO LIBRARY
        // =====================================================================
        Rectangle {
            objectName: "macroLibraryPane"
            Layout.preferredWidth: 280
            Layout.minimumWidth: 240
            Layout.fillHeight: true
            radius: 10
            color: root.colors.panel
            border.width: 1
            border.color: root.colors.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: root.tr("macroEditor.libraryTitle", null, "Bibliothèque")
                        color: root.colors.text
                        font.pixelSize: 15
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    Rectangle {
                        implicitHeight: 20
                        implicitWidth: engineLbl.implicitWidth + 12
                        radius: 10
                        color: root.macroEngine === "tenor"
                            ? Qt.rgba(root.colors.accent.r, root.colors.accent.g, root.colors.accent.b, 0.18)
                            : root.colors.surface
                        border.width: 1
                        border.color: root.macroEngine === "tenor" ? root.colors.accent : root.colors.border
                        Text {
                            id: engineLbl
                            anchors.centerIn: parent
                            text: root.macroEngine === "tenor" ? "Tenor" : "Fallback"
                            color: root.macroEngine === "tenor" ? root.colors.accentText : root.colors.muted
                            font.pixelSize: 10
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                    }
                }

                // Quick create buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    StudioButton {
                        objectName: "macroCreateSequenceBtn"
                        Layout.fillWidth: true
                        implicitHeight: 32
                        font.pixelSize: 12
                        highlighted: true
                        text: "+ " + root.tr("macroEditor.newSequence", null, "Séquence")
                        onClicked: root.createNewMacro("sequence")
                    }
                    StudioButton {
                        objectName: "macroCreateSwitchBtn"
                        Layout.fillWidth: true
                        implicitHeight: 32
                        font.pixelSize: 12
                        text: "+ " + root.tr("macroEditor.newSwitch", null, "Bascule A/B")
                        onClicked: root.createNewMacro("switch")
                    }
                }

                // Search input
                TextField {
                    objectName: "macroLibrarySearch"
                    Layout.fillWidth: true
                    implicitHeight: 32
                    font.pixelSize: 12
                    color: root.colors.text
                    placeholderTextColor: root.colors.muted
                    placeholderText: root.tr("macroEditor.searchMacrosPlaceholder", null, "Rechercher une macro…")
                    text: root.librarySearch
                    onTextChanged: root.librarySearch = text
                    background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 7 }
                }

                // Mode filter chips
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: [
                            { id: "all", label: root.tr("macroEditor.filterAll", null, "Toutes") },
                            { id: "sequence", label: root.tr("macroEditor.modeSequence", null, "Séquence") },
                            { id: "switch", label: root.tr("macroEditor.modeSwitch", null, "Bascule") }
                        ]
                        delegate: StudioButton {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 26
                            font.pixelSize: 11
                            highlighted: root.libraryModeFilter === modelData.id
                            text: modelData.label
                            onClicked: root.libraryModeFilter = modelData.id
                        }
                    }
                }

                // Macro list
                ListView {
                    id: macroListView
                    objectName: "macroLibraryList"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.filteredMacros
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        id: macroCard
                        required property var modelData
                        required property int index
                        width: macroListView.width
                        implicitHeight: cardCol.implicitHeight + 14
                        radius: 8
                        readonly property bool isSelected: modelData.id === root.selectedMacroId
                        readonly property bool isRunning: modelData.id === root.runningMacroId
                        readonly property var usage: root.sdRuntime ? root.sdRuntime.macroUsageSummary(modelData.id) : ({ total: 0, streamDeckKeys: 0, deckWidgets: 0 })
                        readonly property int stepCount: (Array.isArray(modelData.steps) ? modelData.steps.length : 0)
                            + (modelData.mode === "switch" && Array.isArray(modelData.stepsB) ? modelData.stepsB.length : 0)
                        readonly property int durMs: MacroReg.totalDelayMs(modelData.steps)
                            + (modelData.mode === "switch" ? MacroReg.totalDelayMs(modelData.stepsB) : 0)

                        color: isSelected ? root.colors.selected
                            : cardMouse.containsMouse ? root.colors.hover : root.colors.surface
                        border.width: (isSelected || isRunning) ? 1.5 : 1
                        border.color: isRunning ? "#22c55e"
                            : isSelected ? root.colors.accent : root.colors.border

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedMacroId = macroCard.modelData.id
                                root.editingStateB = false
                                root.selectedStepIndex = -1
                                root.confirmDeleteId = ""
                            }
                        }

                        ColumnLayout {
                            id: cardCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    width: 10; height: 10; radius: 5
                                    color: macroCard.modelData.color || root.colors.accent
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: macroCard.modelData.name
                                    color: macroCard.isSelected ? root.colors.accentText : root.colors.text
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }

                                Rectangle {
                                    implicitHeight: 18
                                    implicitWidth: modeTxt.implicitWidth + 8
                                    radius: 5
                                    color: root.colors.bg
                                    border.width: 1
                                    border.color: root.colors.border
                                    Text {
                                        id: modeTxt
                                        anchors.centerIn: parent
                                        text: macroCard.modelData.mode === "switch" ? "⇄ A/B" : "▶"
                                        color: root.colors.muted
                                        font.pixelSize: 10
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        const st = macroCard.stepCount > 1
                                            ? root.tr("streamdeck.macro.stepsPlural", { count: macroCard.stepCount }, macroCard.stepCount + " étapes")
                                            : root.tr("streamdeck.macro.stepsSingle", { count: macroCard.stepCount }, macroCard.stepCount + " étape")
                                        const dur = macroCard.durMs > 0 ? (" · " + MacroReg.formatDuration(macroCard.durMs)) : ""
                                        const usg = macroCard.usage.total > 0
                                            ? (" · " + root.tr("macroEditor.usageBadge", { count: macroCard.usage.total }, "×" + macroCard.usage.total))
                                            : ""
                                        return st + dur + usg
                                    }
                                    color: root.colors.muted
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                StudioButton {
                                    visible: macroCard.isSelected || cardMouse.containsMouse
                                    implicitWidth: 24; implicitHeight: 22; font.pixelSize: 11
                                    leftPadding: 0; rightPadding: 0
                                    text: "⧉"
                                    ToolTip.visible: hovered
                                    ToolTip.text: root.tr("macroEditor.duplicateMacro", null, "Dupliquer")
                                    onClicked: root.duplicateSelectedMacro(macroCard.modelData.id)
                                }
                                StudioButton {
                                    visible: macroCard.isSelected || cardMouse.containsMouse
                                    implicitWidth: 24; implicitHeight: 22; font.pixelSize: 11
                                    leftPadding: 0; rightPadding: 0
                                    text: "×"
                                    ToolTip.visible: hovered
                                    ToolTip.text: root.tr("macroEditor.deleteMacro", null, "Supprimer")
                                    onClicked: {
                                        if (macroCard.usage.total > 0 && root.confirmDeleteId !== macroCard.modelData.id) {
                                            root.confirmDeleteId = macroCard.modelData.id
                                        } else {
                                            root.deleteMacroConfirmed(macroCard.modelData.id)
                                        }
                                    }
                                }
                            }

                            // Inline usage warning confirmation before deleting a referenced macro
                            RowLayout {
                                visible: root.confirmDeleteId === macroCard.modelData.id
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    Layout.fillWidth: true
                                    text: root.tr("macroEditor.deleteUsedWarning", { count: macroCard.usage.total }, "Utilisée (" + macroCard.usage.total + ") — confirmer ?")
                                    color: "#ef4444"
                                    font.pixelSize: 11
                                    font.bold: true
                                    wrapMode: Text.WordWrap
                                    textFormat: Text.PlainText
                                }
                                StudioButton {
                                    implicitHeight: 22; font.pixelSize: 11
                                    text: root.tr("macroEditor.confirmDelete", null, "Oui")
                                    onClicked: root.deleteMacroConfirmed(macroCard.modelData.id)
                                }
                                StudioButton {
                                    implicitHeight: 22; font.pixelSize: 11
                                    text: root.tr("macroEditor.cancelDelete", null, "Non")
                                    onClicked: root.confirmDeleteId = ""
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredMacros.length === 0
                        width: parent.width - 20
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.allMacros.length === 0
                            ? root.tr("macroEditor.emptyLibrary", null, "Aucune macro dans ce profil.\nCrée ta première séquence ci-dessus.")
                            : root.tr("macroEditor.noSearchMatch", null, "Aucune macro ne correspond à ce filtre.")
                        color: root.colors.muted
                        font.pixelSize: 12
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // =====================================================================
        // COLUMN 2: VISUAL TIMELINE & LIVE TEST
        // =====================================================================
        Rectangle {
            objectName: "macroTimelinePane"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: root.colors.panel
            border.width: 1
            border.color: root.colors.border

            // Empty state when no macro selected
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.activeMacro === null
                spacing: 12
                width: Math.min(360, parent.width - 40)

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: root.tr("macroEditor.selectOrCreateTitle", null, "Éditeur de macros")
                    color: root.colors.text
                    font.pixelSize: 17
                    font.bold: true
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.tr("macroEditor.selectOrCreateHint", null, "Sélectionne une macro dans la bibliothèque à gauche ou crée une nouvelle séquence multi-actions.")
                    color: root.colors.muted
                    font.pixelSize: 13
                    textFormat: Text.PlainText
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    StudioButton {
                        highlighted: true
                        implicitHeight: 34; font.pixelSize: 12
                        text: "+ " + root.tr("macroEditor.newSequence", null, "Séquence")
                        onClicked: root.createNewMacro("sequence")
                    }
                    StudioButton {
                        implicitHeight: 34; font.pixelSize: 12
                        text: "+ " + root.tr("macroEditor.newSwitch", null, "Bascule A/B")
                        onClicked: root.createNewMacro("switch")
                    }
                }
            }

            // Active macro editor
            ColumnLayout {
                visible: root.activeMacro !== null
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Macro header: Name, Mode, Color dots, Test/Stop
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    TextField {
                        objectName: "macroNameField"
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 14
                        font.bold: true
                        color: root.colors.text
                        placeholderTextColor: root.colors.muted
                        placeholderText: root.tr("streamdeck.macro.namePlaceholder", null, "Nom de la macro…")
                        text: root.activeMacro ? root.activeMacro.name : ""
                        background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 7 }
                        onEditingFinished: {
                            const trimmed = text.trim()
                            if (trimmed && root.activeMacro && trimmed !== root.activeMacro.name)
                                root.commitMacroPatch({ name: trimmed })
                        }
                    }

                    // Mode toggle (Sequence / Switch)
                    StudioButton {
                        implicitHeight: 34; font.pixelSize: 12
                        highlighted: root.activeMacro && root.activeMacro.mode !== "switch"
                        text: "▶ " + root.tr("macroEditor.modeSequence", null, "Séquence")
                        onClicked: {
                            if (root.activeMacro && root.activeMacro.mode !== "sequence") {
                                root.editingStateB = false
                                root.commitMacroPatch({ mode: "sequence" })
                            }
                        }
                    }
                    StudioButton {
                        implicitHeight: 34; font.pixelSize: 12
                        highlighted: root.activeMacro && root.activeMacro.mode === "switch"
                        text: "⇄ " + root.tr("macroEditor.modeSwitch", null, "Bascule")
                        onClicked: {
                            if (root.activeMacro && root.activeMacro.mode !== "switch")
                                root.commitMacroPatch({ mode: "switch" })
                        }
                    }

                    // Live Test / Stop button
                    StudioButton {
                        objectName: "macroTestRunBtn"
                        visible: !root.activeMacroRunning
                        implicitHeight: 34; font.pixelSize: 12
                        highlighted: true
                        enabled: MacroReg.activeStepsCount(root.currentSteps) > 0
                        text: root.activeMacro && root.activeMacro.mode === "switch"
                            ? ("▶ " + (root.editingStateB ? root.tr("macroEditor.testB", null, "Tester B") : root.tr("macroEditor.testA", null, "Tester A")))
                            : ("▶ " + root.tr("macroEditor.testBtn", null, "Tester"))
                        onClicked: {
                            if (root.sdRuntime && root.activeMacro)
                                root.sdRuntime.testMacro(root.activeMacro.id, root.editingStateB)
                        }
                    }
                    StudioButton {
                        objectName: "macroTestStopBtn"
                        visible: root.activeMacroRunning
                        implicitHeight: 34; font.pixelSize: 12
                        text: "■ " + root.tr("macroEditor.stopBtn", null, "Arrêter")
                        onClicked: if (root.sdRuntime) root.sdRuntime.stopRunningMacro()
                    }
                }

                // Description + Color dots row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        font.pixelSize: 12
                        color: root.colors.text
                        placeholderTextColor: root.colors.muted
                        placeholderText: root.tr("macroEditor.descriptionPlaceholder", null, "Description courte (optionnel)…")
                        text: root.activeMacro ? (root.activeMacro.description || "") : ""
                        background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                        onEditingFinished: {
                            if (root.activeMacro && text.trim() !== (root.activeMacro.description || ""))
                                root.commitMacroPatch({ description: text.trim() })
                        }
                    }

                    RowLayout {
                        spacing: 4
                        Repeater {
                            model: MacroReg.DEFAULT_MACRO_COLORS
                            delegate: Rectangle {
                                required property string modelData
                                width: 16; height: 16; radius: 8
                                color: modelData
                                border.width: (root.activeMacro && root.activeMacro.color === modelData) ? 2 : 0
                                border.color: root.colors.text
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.commitMacroPatch({ color: modelData })
                                }
                            }
                        }
                    }
                }

                // Switch A / B state tabs + label
                RowLayout {
                    visible: root.activeMacro && root.activeMacro.mode === "switch"
                    Layout.fillWidth: true
                    spacing: 6
                    StudioButton {
                        implicitHeight: 28; font.pixelSize: 12
                        highlighted: !root.editingStateB
                        text: root.tr("streamdeck.param.stateA", null, "État A (OFF)")
                        onClicked: { root.editingStateB = false; root.selectedStepIndex = -1 }
                    }
                    StudioButton {
                        implicitHeight: 28; font.pixelSize: 12
                        highlighted: root.editingStateB
                        text: root.tr("streamdeck.param.stateB", null, "État B (ON)")
                        onClicked: { root.editingStateB = true; root.selectedStepIndex = -1 }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 28; font.pixelSize: 12
                        color: root.colors.text; placeholderTextColor: root.colors.muted
                        placeholderText: root.editingStateB
                            ? root.tr("streamdeck.param.labelB", null, "Libellé État B…")
                            : root.tr("streamdeck.param.labelA", null, "Libellé État A…")
                        text: root.activeMacro ? (root.editingStateB ? (root.activeMacro.labelB || "") : (root.activeMacro.labelA || "")) : ""
                        background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                        onEditingFinished: {
                            if (root.editingStateB) root.commitMacroPatch({ labelB: text.trim() })
                            else root.commitMacroPatch({ labelA: text.trim() })
                        }
                    }
                }

                // Live execution banner
                Rectangle {
                    visible: root.activeMacroRunning
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 7
                    color: Qt.rgba(0.13, 0.77, 0.37, 0.14)
                    border.width: 1
                    border.color: "#22c55e"
                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 8
                        Rectangle {
                            width: 8; height: 8; radius: 4; color: "#22c55e"
                            SequentialAnimation on opacity {
                                running: root.activeMacroRunning
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.25; duration: 450 }
                                NumberAnimation { from: 0.25; to: 1.0; duration: 450 }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: {
                                const remMs = root.runningMacroWaitUntilMs > root.liveNowMs
                                    ? Math.max(0, root.runningMacroWaitUntilMs - root.liveNowMs) : 0
                                const base = root.tr("macroEditor.runningProgress", { step: root.runningMacroStep, total: root.runningMacroTotal },
                                    "Exécution en cours — étape " + root.runningMacroStep + " / " + root.runningMacroTotal)
                                return remMs > 0 ? (base + " · " + MacroReg.formatDuration(remMs)) : base
                            }
                            color: "#22c55e"
                            font.pixelSize: 12
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                    }
                }

                // Summary bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: {
                            const n = root.currentSteps.length
                            if (n === 0) return root.tr("streamdeck.macro.emptyStepsHint", null, "Ajoute une ou plusieurs actions et des pauses pour construire ta séquence.")
                            const activeN = MacroReg.activeStepsCount(root.currentSteps)
                            const base = n > 1
                                ? root.tr("streamdeck.macro.stepsPlural", { count: n }, n + " étapes")
                                : root.tr("streamdeck.macro.stepsSingle", { count: n }, n + " étape")
                            const disabledTxt = activeN < n
                                ? (" (" + activeN + " " + root.tr("macroEditor.activeStepsLabel", null, "actives") + ")")
                                : ""
                            const pauseMs = MacroReg.totalDelayMs(root.currentSteps)
                            return base + disabledTxt + (pauseMs > 0 ? (" · " + MacroReg.formatDuration(pauseMs)) : "")
                        }
                        color: root.colors.muted
                        font.pixelSize: 12
                        textFormat: Text.PlainText
                    }
                    Text {
                        text: root.currentSteps.length + " / " + MacroReg.MAX_STEPS
                        color: root.colors.muted
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }

                // Visual vertical timeline
                Flickable {
                    id: timelineFlick
                    objectName: "macroTimelineFlick"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: Math.max(height, timelineCol.implicitHeight + 16)
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: timelineCol
                        width: timelineFlick.width - 10
                        spacing: 6

                        Repeater {
                            model: root.currentSteps
                            delegate: Item {
                                id: stepRow
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: stepCardRect.implicitHeight

                                readonly property bool isSelected: root.selectedStepIndex === index
                                readonly property bool isEnabled: modelData.enabled !== false
                                readonly property bool isLiveStep: root.activeMacroRunning
                                    && root.runningMacroOrigIndex === index
                                    && (root.activeMacro.mode !== "switch" || root.runningMacroStateB === root.editingStateB)
                                readonly property string catId: root.categoryForAction(modelData.actionType)
                                readonly property color catCol: root.categoryColor(catId)

                                // Drop indicator bar
                                Rectangle {
                                    visible: root.dragFromIndex >= 0 && root.dragHoverIndex === stepRow.index && root.dragFromIndex !== stepRow.index
                                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: -3 }
                                    height: 3; radius: 2
                                    color: root.colors.accent
                                    z: 10
                                }

                                // Vertical connector line between steps
                                Rectangle {
                                    visible: stepRow.index < root.currentSteps.length - 1
                                    x: 20
                                    y: stepCardRect.height
                                    width: 2
                                    height: 6
                                    color: root.colors.border
                                }

                                Rectangle {
                                    id: stepCardRect
                                    anchors { left: parent.left; right: parent.right }
                                    implicitHeight: stepContentCol.implicitHeight + 14
                                    radius: 8
                                    opacity: stepRow.isEnabled ? 1.0 : 0.48
                                    color: stepRow.isLiveStep ? Qt.rgba(0.13, 0.77, 0.37, 0.14)
                                        : stepRow.isSelected ? root.colors.selected
                                        : stepArea.containsMouse ? root.colors.hover : root.colors.surface
                                    border.width: (stepRow.isSelected || stepRow.isLiveStep) ? 1.5 : 1
                                    border.color: stepRow.isLiveStep ? "#22c55e"
                                        : stepRow.isSelected ? root.colors.accent : root.colors.border

                                    MouseArea {
                                        id: stepArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedStepIndex = stepRow.index
                                            root.rightPanelTab = "inspector"
                                        }
                                    }

                                    ColumnLayout {
                                        id: stepContentCol
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                                        spacing: 5

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            // Drag handle
                                            Text {
                                                text: "⋮⋮"
                                                color: root.colors.muted
                                                font.pixelSize: 13
                                                textFormat: Text.PlainText
                                                MouseArea {
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                    onPressed: {
                                                        root.dragFromIndex = stepRow.index
                                                        root.dragHoverIndex = stepRow.index
                                                    }
                                                    onPositionChanged: mouse => {
                                                        if (root.dragFromIndex < 0) return
                                                        const pt = mapToItem(timelineCol, mouse.x, mouse.y)
                                                        const estH = Math.max(44, stepCardRect.height + 6)
                                                        const target = Math.max(0, Math.min(root.currentSteps.length - 1, Math.floor(pt.y / estH)))
                                                        root.dragHoverIndex = target
                                                    }
                                                    onReleased: {
                                                        if (root.dragFromIndex >= 0 && root.dragHoverIndex >= 0 && root.dragFromIndex !== root.dragHoverIndex) {
                                                            root.moveStep(root.dragFromIndex, root.dragHoverIndex)
                                                        }
                                                        root.dragFromIndex = -1
                                                        root.dragHoverIndex = -1
                                                    }
                                                    onCanceled: {
                                                        root.dragFromIndex = -1
                                                        root.dragHoverIndex = -1
                                                    }
                                                }
                                            }

                                            // Step number badge
                                            Rectangle {
                                                width: 24; height: 24; radius: 12
                                                color: stepRow.isLiveStep ? "#22c55e" : stepRow.catCol
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(stepRow.index + 1)
                                                    color: "#ffffff"
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    textFormat: Text.PlainText
                                                }
                                            }

                                            // Summary + category + note
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: {
                                                            void root.activeLocale
                                                            return MacroReg.stepSummary(stepRow.modelData, root.allCandidates, root.i18n)
                                                        }
                                                        color: root.colors.text
                                                        font.pixelSize: 13
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                        textFormat: Text.PlainText
                                                    }
                                                    Rectangle {
                                                        implicitHeight: 18
                                                        implicitWidth: catPillTxt.implicitWidth + 10
                                                        radius: 9
                                                        color: Qt.rgba(stepRow.catCol.r, stepRow.catCol.g, stepRow.catCol.b, 0.16)
                                                        Text {
                                                            id: catPillTxt
                                                            anchors.centerIn: parent
                                                            text: root.categoryLabel(stepRow.catId)
                                                            color: stepRow.catCol
                                                            font.pixelSize: 10
                                                            font.bold: true
                                                            textFormat: Text.PlainText
                                                        }
                                                    }
                                                }
                                                Text {
                                                    visible: !!(stepRow.modelData.note || stepRow.modelData.delayMs > 0 || !stepRow.isEnabled)
                                                    Layout.fillWidth: true
                                                    text: {
                                                        const parts = []
                                                        if (!stepRow.isEnabled) parts.push(root.tr("macroEditor.stepDisabledTag", null, "Désactivée"))
                                                        if (stepRow.modelData.delayMs > 0) parts.push("+" + MacroReg.formatDuration(stepRow.modelData.delayMs))
                                                        if (stepRow.modelData.note) parts.push(String(stepRow.modelData.note))
                                                        return parts.join(" · ")
                                                    }
                                                    color: root.colors.muted
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                    textFormat: Text.PlainText
                                                }
                                            }

                                            // Step quick actions: enable/disable, duplicate, up, down, delete
                                            StudioButton {
                                                implicitWidth: 26; implicitHeight: 26; font.pixelSize: 11
                                                leftPadding: 0; rightPadding: 0
                                                text: stepRow.isEnabled ? "●" : "○"
                                                ToolTip.visible: hovered
                                                ToolTip.text: stepRow.isEnabled
                                                    ? root.tr("macroEditor.disableStep", null, "Désactiver l'étape")
                                                    : root.tr("macroEditor.enableStep", null, "Activer l'étape")
                                                onClicked: root.updateStepAt(stepRow.index, { enabled: !stepRow.isEnabled })
                                            }
                                            StudioButton {
                                                implicitWidth: 26; implicitHeight: 26; font.pixelSize: 11
                                                leftPadding: 0; rightPadding: 0
                                                text: "⧉"
                                                enabled: root.currentSteps.length < MacroReg.MAX_STEPS
                                                ToolTip.visible: hovered
                                                ToolTip.text: root.tr("macroEditor.duplicateStep", null, "Dupliquer l'étape")
                                                onClicked: root.duplicateStep(stepRow.index)
                                            }
                                            StudioButton {
                                                implicitWidth: 24; implicitHeight: 26; font.pixelSize: 11
                                                leftPadding: 0; rightPadding: 0
                                                text: "↑"
                                                enabled: stepRow.index > 0
                                                onClicked: root.moveStep(stepRow.index, stepRow.index - 1)
                                            }
                                            StudioButton {
                                                implicitWidth: 24; implicitHeight: 26; font.pixelSize: 11
                                                leftPadding: 0; rightPadding: 0
                                                text: "↓"
                                                enabled: stepRow.index < root.currentSteps.length - 1
                                                onClicked: root.moveStep(stepRow.index, stepRow.index + 1)
                                            }
                                            StudioButton {
                                                implicitWidth: 24; implicitHeight: 26; font.pixelSize: 12
                                                leftPadding: 0; rightPadding: 0
                                                text: "×"
                                                onClicked: root.removeStep(stepRow.index)
                                            }
                                        }

                                        // Quick delay preset chips directly on macro_delay cards
                                        RowLayout {
                                            visible: stepRow.modelData.actionType === "macro_delay"
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 44
                                            spacing: 4
                                            Repeater {
                                                model: MacroReg.DELAY_PRESETS
                                                delegate: StudioButton {
                                                    required property var modelData
                                                    implicitHeight: 22; font.pixelSize: 11
                                                    highlighted: stepRow.modelData.params && Number(stepRow.modelData.params.ms) === modelData.ms
                                                    text: modelData.label
                                                    onClicked: {
                                                        const p = Object.assign({}, stepRow.modelData.params || ({}), { ms: modelData.ms })
                                                        root.updateStepAt(stepRow.index, { params: p })
                                                    }
                                                }
                                            }
                                            Item { Layout.fillWidth: true }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom quick-add bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    StudioButton {
                        objectName: "macroTimelineAddActionBtn"
                        Layout.fillWidth: true
                        implicitHeight: 32; font.pixelSize: 12
                        highlighted: true
                        enabled: root.currentSteps.length < MacroReg.MAX_STEPS
                        text: "+ " + root.tr("macroEditor.addActionCatalog", null, "Ajouter une action")
                        onClicked: root.rightPanelTab = "catalog"
                    }
                    StudioButton {
                        objectName: "macroTimelineAddDelayBtn"
                        implicitHeight: 32; font.pixelSize: 12
                        enabled: root.currentSteps.length < MacroReg.MAX_STEPS
                        text: "+ " + root.tr("streamdeck.macro.addDelayBtn", null, "Pause") + " (1 s)"
                        onClicked: root.insertStep("macro_delay", { ms: 1000 })
                    }
                    StudioButton {
                        implicitHeight: 32; font.pixelSize: 12
                        enabled: root.currentSteps.length < MacroReg.MAX_STEPS
                        text: "+ " + root.tr("macroEditor.addPulseBtn", null, "Aller-retour OBS")
                        onClicked: root.insertStep("obs_source_pulse", { ms: 2000 })
                    }
                }
            }
        }

        // =====================================================================
        // COLUMN 3: STEP INSPECTOR & ACTION CATALOG
        // =====================================================================
        Rectangle {
            objectName: "macroRightPane"
            Layout.preferredWidth: 340
            Layout.minimumWidth: 290
            Layout.fillHeight: true
            radius: 10
            color: root.colors.panel
            border.width: 1
            border.color: root.colors.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                // Segmented switcher: Inspector | Catalog
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    StudioButton {
                        Layout.fillWidth: true
                        implicitHeight: 30; font.pixelSize: 12
                        highlighted: root.rightPanelTab === "inspector"
                        text: root.tr("macroEditor.tabInspector", null, "Propriétés étape")
                        onClicked: root.rightPanelTab = "inspector"
                    }
                    StudioButton {
                        Layout.fillWidth: true
                        implicitHeight: 30; font.pixelSize: 12
                        highlighted: root.rightPanelTab === "catalog"
                        text: root.tr("macroEditor.tabCatalog", null, "Catalogue actions")
                        onClicked: root.rightPanelTab = "catalog"
                    }
                }

                // -------------------------------------------------------------
                // TAB A: ACTION CATALOG
                // -------------------------------------------------------------
                ColumnLayout {
                    visible: root.rightPanelTab === "catalog"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    TextField {
                        objectName: "macroCatalogSearch"
                        Layout.fillWidth: true
                        implicitHeight: 32; font.pixelSize: 12
                        color: root.colors.text; placeholderTextColor: root.colors.muted
                        placeholderText: root.tr("macroEditor.searchActionsPlaceholder", null, "Rechercher une action…")
                        text: root.catalogSearch
                        onTextChanged: root.catalogSearch = text
                        background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 7 }
                    }

                    // Category chips (wrapped flow)
                    Flow {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: MacroReg.STEP_CATEGORIES
                            delegate: StudioButton {
                                required property var modelData
                                implicitHeight: 24; font.pixelSize: 11
                                leftPadding: 8; rightPadding: 8
                                highlighted: root.catalogCategory === modelData.id
                                text: root.tr(modelData.labelKey, null, modelData.fallback)
                                onClicked: root.catalogCategory = modelData.id
                            }
                        }
                    }

                    ListView {
                        id: catalogList
                        objectName: "macroCatalogList"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: root.filteredCatalog
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: catItem
                            required property var modelData
                            width: catalogList.width
                            implicitHeight: 38
                            radius: 7
                            readonly property color cCol: root.categoryColor(modelData.category)
                            color: catMouse.containsMouse ? root.colors.hover : root.colors.surface
                            border.width: 1
                            border.color: catMouse.containsMouse ? root.colors.accent : root.colors.border

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: root.activeMacro !== null && root.currentSteps.length < MacroReg.MAX_STEPS
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    const defP = catItem.modelData.id === "macro_delay"
                                        ? { ms: 1000 }
                                        : (catItem.modelData.id === "obs_source_pulse" ? { ms: 2000 } : ({}))
                                    root.insertStep(catItem.modelData.id, defP)
                                }
                            }

                            RowLayout {
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                spacing: 8
                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    color: catItem.cCol
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: catItem.modelData.title
                                    color: root.colors.text
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    text: "+"
                                    color: root.colors.accentText
                                    font.pixelSize: 14
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // TAB B: STEP INSPECTOR
                // -------------------------------------------------------------
                Flickable {
                    id: inspectorFlick
                    visible: root.rightPanelTab === "inspector"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: inspectorCol.implicitHeight + 12
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: inspectorCol
                        width: inspectorFlick.width - 8
                        spacing: 10

                        Text {
                            visible: root.selectedStep === null
                            Layout.fillWidth: true
                            Layout.topMargin: 24
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: root.tr("macroEditor.selectStepHint", null, "Sélectionne une étape dans la timeline pour modifier ses paramètres, ou ajoute une action depuis le catalogue.")
                            color: root.colors.muted
                            font.pixelSize: 12
                            textFormat: Text.PlainText
                        }

                        ColumnLayout {
                            visible: root.selectedStep !== null
                            Layout.fillWidth: true
                            spacing: 8

                            readonly property var stepParamsSchema: root.selectedStep ? root.paramsForStepAction(root.selectedStep.actionType) : []
                            readonly property var stepParams: (root.selectedStep && root.selectedStep.params && typeof root.selectedStep.params === "object")
                                ? root.selectedStep.params : ({})

                            StudioFieldLabel {
                                theme: root.colors
                                text: root.tr("macroEditor.stepActionLabel", null, "Action de l'étape")
                            }
                            StudioComboBox {
                                Layout.fillWidth: true; popupZoom: root.popupZoom
                                model: root.allCandidates.map(c => c.title)
                                currentIndex: root.selectedStep
                                    ? Math.max(0, root.allCandidates.findIndex(c => c.id === root.selectedStep.actionType)) : 0
                                onActivated: idx => {
                                    if (idx >= 0 && idx < root.allCandidates.length && root.selectedStepIndex >= 0)
                                        root.updateStepAt(root.selectedStepIndex, { actionType: root.allCandidates[idx].id, params: {} })
                                }
                            }

                            StudioCheckBox {
                                theme: root.colors
                                text: root.tr("macroEditor.stepEnabledCheckbox", null, "Étape activée")
                                checked: root.selectedStep ? (root.selectedStep.enabled !== false) : true
                                onToggled: {
                                    if (root.selectedStepIndex >= 0)
                                        root.updateStepAt(root.selectedStepIndex, { enabled: checked })
                                }
                            }

                            // Dynamic parameters
                            Repeater {
                                model: parent.stepParamsSchema
                                delegate: ColumnLayout {
                                    id: pRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 4
                                    readonly property string pKey: String(modelData.key || "")
                                    readonly property string pLabelKey: String(modelData.labelKey || "")
                                    readonly property string pType: String(modelData.type || "string")
                                    readonly property var curParams: (root.selectedStep && root.selectedStep.params) ? root.selectedStep.params : ({})
                                    readonly property var srcOpts: (modelData.source && typeof root.optionsForSource === "function")
                                        ? root.optionsForSource(modelData.source, curParams) : []
                                    readonly property var curVal: curParams[pKey] !== undefined
                                        ? curParams[pKey]
                                        : (modelData.default !== undefined ? modelData.default : (pType === "bool" ? false : (pType === "int" ? 0 : "")))
                                    readonly property bool canBrowseFile: root.selectedStep !== null
                                        && ((root.selectedStep.actionType === "sys_open" && pKey === "target")
                                            || (root.selectedStep.actionType === "sys_command" && pKey === "command"))

                                    StudioFieldLabel {
                                        theme: root.colors
                                        text: SD.paramLabel(pRow.modelData, root.i18n)
                                    }

                                    StudioComboBox {
                                        visible: pRow.pType === "string" && pRow.srcOpts.length > 0
                                        Layout.fillWidth: true; popupZoom: root.popupZoom
                                        model: pRow.srcOpts.map(o => o.label)
                                        currentIndex: Math.max(0, pRow.srcOpts.findIndex(o => o.value === String(pRow.curVal || "")))
                                        onActivated: idx => {
                                            if (idx >= 0 && idx < pRow.srcOpts.length)
                                                root.updateSelectedStepParam(pRow.pKey, pRow.srcOpts[idx].value, pRow.pLabelKey, pRow.srcOpts[idx].value ? pRow.srcOpts[idx].label : "")
                                        }
                                    }

                                    RowLayout {
                                        visible: (pRow.pType === "string" && !pRow.pLabelKey) || pRow.pType === "color"
                                        Layout.fillWidth: true
                                        spacing: 6
                                        TextField {
                                            Layout.fillWidth: true; implicitHeight: 32; font.pixelSize: 12
                                            color: root.colors.text; placeholderTextColor: root.colors.muted
                                            placeholderText: SD.paramPlaceholder(pRow.modelData, root.i18n)
                                            text: String(pRow.curVal || "")
                                            background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                            onEditingFinished: root.updateSelectedStepParam(pRow.pKey, text.trim())
                                        }
                                        StudioButton {
                                            visible: pRow.canBrowseFile && root.fileBrowser !== null
                                            implicitHeight: 32; font.pixelSize: 11
                                            text: root.tr("macroEditor.browseBtn", null, "Parcourir…")
                                            onClicked: root.browseFileForStepParam(pRow.pKey, pRow.curVal)
                                        }
                                    }

                                    RowLayout {
                                        visible: pRow.pType === "int"
                                        Layout.fillWidth: true
                                        spacing: 6
                                        TextField {
                                            Layout.fillWidth: true; implicitHeight: 32; font.pixelSize: 12
                                            color: root.colors.text; placeholderTextColor: root.colors.muted
                                            text: String(pRow.curVal)
                                            validator: IntValidator {
                                                bottom: pRow.modelData.min !== undefined ? pRow.modelData.min : -999999
                                                top: pRow.modelData.max !== undefined ? pRow.modelData.max : 999999
                                            }
                                            background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                            onEditingFinished: {
                                                const v = parseInt(text, 10)
                                                if (!isNaN(v)) root.updateSelectedStepParam(pRow.pKey, v)
                                            }
                                        }
                                    }

                                    StudioComboBox {
                                        visible: pRow.pType === "choice" && Array.isArray(pRow.modelData.choices)
                                        Layout.fillWidth: true; popupZoom: root.popupZoom
                                        readonly property var chList: Array.isArray(pRow.modelData.choices) ? pRow.modelData.choices : []
                                        model: chList.map(c => SD.choiceLabel(c, root.i18n))
                                        currentIndex: Math.max(0, chList.findIndex(c => String(c.value) === String(pRow.curVal)))
                                        onActivated: idx => {
                                            if (idx >= 0 && idx < chList.length)
                                                root.updateSelectedStepParam(pRow.pKey, chList[idx].value)
                                        }
                                    }

                                    StudioCheckBox {
                                        visible: pRow.pType === "bool"
                                        theme: root.colors
                                        text: SD.paramLabel(pRow.modelData, root.i18n)
                                        checked: !!pRow.curVal
                                        onToggled: root.updateSelectedStepParam(pRow.pKey, checked)
                                    }
                                }
                            }

                            // Post-step delay (only for non-delay steps)
                            ColumnLayout {
                                visible: root.selectedStep !== null && root.selectedStep.actionType !== "macro_delay"
                                Layout.fillWidth: true
                                spacing: 4
                                StudioFieldLabel {
                                    theme: root.colors
                                    text: root.tr("macroEditor.postDelayLabel", null, "Temporisation après l'étape (ms)")
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                                    color: root.colors.text; placeholderTextColor: root.colors.muted
                                    text: String(root.selectedStep ? (root.selectedStep.delayMs || 0) : 0)
                                    validator: IntValidator { bottom: 0; top: 60000 }
                                    background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                    onEditingFinished: {
                                        const v = parseInt(text, 10)
                                        if (!isNaN(v) && root.selectedStepIndex >= 0)
                                            root.updateStepAt(root.selectedStepIndex, { delayMs: Math.max(0, Math.min(60000, v)) })
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Repeater {
                                        model: [
                                            { ms: 0, label: "0" },
                                            { ms: 250, label: "250 ms" },
                                            { ms: 500, label: "0,5 s" },
                                            { ms: 1000, label: "1 s" },
                                            { ms: 2000, label: "2 s" }
                                        ]
                                        delegate: StudioButton {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            implicitHeight: 24; font.pixelSize: 10
                                            leftPadding: 2; rightPadding: 2
                                            highlighted: root.selectedStep && (root.selectedStep.delayMs || 0) === modelData.ms
                                            text: modelData.label
                                            onClicked: if (root.selectedStepIndex >= 0) root.updateStepAt(root.selectedStepIndex, { delayMs: modelData.ms })
                                        }
                                    }
                                }
                            }

                            // Step note
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                StudioFieldLabel {
                                    theme: root.colors
                                    text: root.tr("macroEditor.stepNoteLabel", null, "Note / commentaire")
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                                    color: root.colors.text; placeholderTextColor: root.colors.muted
                                    placeholderText: root.tr("macroEditor.stepNotePlaceholder", null, "Ex. Attendre la fin de la transition…")
                                    text: root.selectedStep ? (root.selectedStep.note || "") : ""
                                    background: StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                    onEditingFinished: {
                                        if (root.selectedStepIndex >= 0)
                                            root.updateStepAt(root.selectedStepIndex, { note: text.trim() })
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

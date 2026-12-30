import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../widgets/ObsMacro.js" as ObsMacro

StudioFold {
    id: panel
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property bool editable: !!win.selected && win.selected.kind === "obs_macro" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? ObsMacro.effective(win.store, win.selected.wid) : ObsMacro.preferences("{}"))
    }
    readonly property var steps: Array.isArray(prefs.steps) ? prefs.steps : []
    readonly property var obsData: win.service && win.service.obs ? win.service.obs : ({})
    readonly property bool obsConnected: obsData.obs_connected === true
    readonly property var availableScenes: Array.isArray(obsData.scenes) ? obsData.scenes : []
    readonly property var sceneItemsMap: obsData.scene_items && typeof obsData.scene_items === "object" && !Array.isArray(obsData.scene_items) ? obsData.scene_items : ({})
    readonly property int readyCount: ObsMacro.runnableSteps(steps).length
    readonly property int totalPauseMs: ObsMacro.totalDelayMs(steps)
    title: panel.tr("studio.obs.macroFold", null, "Macro OBS — séquence")
    enabled: editable

    function saveSteps(nextSteps) {
        if (!editable) return
        const normalized = ObsMacro.normalizeStepsJson(JSON.stringify(nextSteps))
        if (normalized === undefined) return
        win.store.setPluginSetting(win.selected.wid, ObsMacro.contract, "stepsJson", normalized)
    }

    function setIcon(iconId) {
        if (!editable || prefs.icon === iconId) return
        win.store.setPluginSetting(win.selected.wid, ObsMacro.contract, "icon", iconId)
    }

    function addActionStep() {
        if (!editable || steps.length >= ObsMacro.MAX_STEPS) return
        const defaultScene = availableScenes.length > 0 ? availableScenes[0] : ""
        saveSteps(steps.concat([{type: "scene", scene: defaultScene}]))
    }

    function addDelayStep() {
        if (!editable || steps.length >= ObsMacro.MAX_STEPS) return
        saveSteps(steps.concat([{type: "delay", ms: 1000}]))
    }

    function updateStep(index, patch) {
        if (!editable || index < 0 || index >= steps.length) return
        const copy = steps.map((s, i) => i === index ? Object.assign({}, s, patch) : s)
        saveSteps(copy)
    }

    function changeStepType(index, nextType) {
        if (!editable || index < 0 || index >= steps.length) return
        const cur = steps[index]
        if (cur.type === nextType) return
        let nextStep
        if (nextType === "delay") {
            nextStep = {type: "delay", ms: cur.ms || 1000}
        } else if (nextType === "scene") {
            nextStep = {type: "scene", scene: cur.scene || (availableScenes.length > 0 ? availableScenes[0] : "")}
        } else if (nextType === "source_pulse") {
            nextStep = {type: "source_pulse", scene: cur.scene || (availableScenes.length > 0 ? availableScenes[0] : ""), source: cur.source || "", ms: cur.ms || 2000}
        } else {
            nextStep = {type: nextType, scene: cur.scene || (availableScenes.length > 0 ? availableScenes[0] : ""), source: cur.source || ""}
        }
        const copy = steps.map((s, i) => i === index ? nextStep : s)
        saveSteps(copy)
    }

    function moveStep(index, delta) {
        if (!editable) return
        const target = index + delta
        if (index < 0 || target < 0 || index >= steps.length || target >= steps.length) return
        const copy = steps.slice()
        const moved = copy.splice(index, 1)[0]
        copy.splice(target, 0, moved)
        saveSteps(copy)
    }

    function removeStep(index) {
        if (!editable || index < 0 || index >= steps.length) return
        saveSteps(steps.filter((_, i) => i !== index))
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioButton {
            objectName: "obsMacroAddAction"
            Layout.fillWidth: true
            text: panel.tr("studio.obs.macroAddAction", null, "+ Action OBS")
            highlighted: true
            enabled: panel.editable && panel.steps.length < ObsMacro.MAX_STEPS
            onClicked: panel.addActionStep()
        }
        StudioButton {
            objectName: "obsMacroAddDelay"
            Layout.fillWidth: true
            text: panel.tr("studio.obs.macroAddDelay", null, "+ Timer / pause")
            enabled: panel.editable && panel.steps.length < ObsMacro.MAX_STEPS
            onClicked: panel.addDelayStep()
        }
    }

    StudioButton {
        objectName: "obsMacroConvertToSharedBtn"
        Layout.fillWidth: true
        implicitHeight: 32; font.pixelSize: 12
        visible: !!(panel.win && panel.win.service && panel.win.service.streamDeckRuntime)
        enabled: panel.editable && panel.steps.length > 0
        text: panel.tr("macroEditor.convertObsToSharedBtn", null, "Convertir en macro partagée ↗")
        onClicked: {
            const rt = panel.win && panel.win.service ? panel.win.service.streamDeckRuntime : null
            if (!rt || typeof rt.convertObsMacroToShared !== "function") return
            const title = (panel.win && panel.win.selected && panel.win.selected.title) ? panel.win.selected.title : "Macro OBS"
            const created = rt.convertObsMacroToShared(title, panel.steps)
            if (created && created.id && panel.win && typeof panel.win.openMacroEditor === "function")
                panel.win.openMacroEditor(created.id)
        }
    }

    StudioSmallText {
        theme: panel.editorColors
        text: panel.steps.length === 0
            ? panel.tr("studio.obs.macroEmpty", null, "Ajoute une ou plusieurs actions OBS et insère un timer pour temporiser entre deux étapes.")
            : panel.tr("studio.obs.macroSummary", { total: panel.steps.length, ready: panel.readyCount }, panel.steps.length + " étape(s) (" + panel.readyCount + " prête(s))") +
              (panel.totalPauseMs > 0 ? panel.tr("studio.obs.macroPauseTotal", { duration: ObsMacro.formatDuration(panel.totalPauseMs) }, " · temporisation totale : " + ObsMacro.formatDuration(panel.totalPauseMs)) : "")
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: panel.steps
            Rectangle {
                id: stepCard
                required property int index
                required property var modelData
                readonly property string stepType: modelData.type || "scene"
                readonly property bool isDelay: stepType === "delay"
                readonly property bool needsSource: stepType === "source_show" || stepType === "source_hide" || stepType === "source_toggle" || stepType === "source_pulse"
                readonly property bool needsDelay: stepType === "delay" || stepType === "source_pulse"
                readonly property var stepItems: modelData.scene && Array.isArray(panel.sceneItemsMap[modelData.scene]) ? panel.sceneItemsMap[modelData.scene] : []
                objectName: "obsMacroStepCard-" + index
                Layout.fillWidth: true
                implicitHeight: cardCol.implicitHeight + 16
                radius: 6
                color: panel.editorColors.surface
                border.color: panel.editorColors.border

                ColumnLayout {
                    id: cardCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: {
                                void panel.activeLocale
                                return "#" + (stepCard.index + 1) + " · " + ObsMacro.stepSummary(stepCard.modelData, panel.i18n)
                            }
                            color: panel.editorColors.text
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        StudioButton {
                            text: "↑"
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30
                            leftPadding: 0; rightPadding: 0
                            enabled: stepCard.index > 0
                            Accessible.name: panel.tr("studio.obs.macroMoveUp", { index: stepCard.index + 1 }, "Monter l’étape " + (stepCard.index + 1))
                            onClicked: panel.moveStep(stepCard.index, -1)
                        }
                        StudioButton {
                            text: "↓"
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30
                            leftPadding: 0; rightPadding: 0
                            enabled: stepCard.index < panel.steps.length - 1
                            Accessible.name: panel.tr("studio.obs.macroMoveDown", { index: stepCard.index + 1 }, "Descendre l’étape " + (stepCard.index + 1))
                            onClicked: panel.moveStep(stepCard.index, 1)
                        }
                        StudioButton {
                            text: "✕"
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30
                            leftPadding: 0; rightPadding: 0
                            Accessible.name: panel.tr("studio.obs.macroDeleteStep", { index: stepCard.index + 1 }, "Supprimer l’étape " + (stepCard.index + 1))
                            onClicked: panel.removeStep(stepCard.index)
                        }
                    }

                    StudioComboBox {
                        id: typeCombo
                        objectName: "obsMacroStepType-" + stepCard.index
                        Layout.fillWidth: true
                        popupZoom: panel.win ? panel.win.uiScale : 1
                        readonly property var typeIds: ObsMacro.stepTypes.map(t => t.id)
                        model: ObsMacro.stepTypes.map(t => panel.tr("studio.obs.macroStep." + t.id, null, t.label))
                        currentIndex: Math.max(0, typeIds.indexOf(stepCard.stepType))
                        onActivated: panel.changeStepType(stepCard.index, typeIds[currentIndex])
                    }

                    // Scene selector (for scene & source_* steps)
                    StudioComboBox {
                        id: stepSceneCombo
                        visible: !stepCard.isDelay && panel.availableScenes.length > 0
                        Layout.fillWidth: true
                        popupZoom: panel.win ? panel.win.uiScale : 1
                        readonly property var sceneKeys: [""].concat(panel.availableScenes)
                        model: [panel.tr("studio.obs.selectScenePrompt", null, "Sélectionner une scène…")].concat(panel.availableScenes)
                        currentIndex: {
                            const idx = sceneKeys.indexOf(stepCard.modelData.scene || "")
                            return idx >= 0 ? idx : 0
                        }
                        onActivated: {
                            const chosen = sceneKeys[currentIndex] || ""
                            if (chosen.length > 0) panel.updateStep(stepCard.index, {scene: chosen})
                        }
                    }

                    TextField {
                        id: stepSceneInput
                        visible: !stepCard.isDelay
                        Layout.fillWidth: true
                        placeholderText: panel.tr("studio.obs.macroScenePlaceholder", null, "Nom exact de la scène OBS…")
                        maximumLength: 256
                        font.pixelSize: 13
                        text: stepCard.modelData.scene || ""
                        onEditingFinished: {
                            const clean = text.trim()
                            if (clean !== (stepCard.modelData.scene || ""))
                                panel.updateStep(stepCard.index, {scene: clean})
                        }
                        background: StudioControlBackground { owner: stepSceneInput; ink: panel.editorColors; down: false; focused: stepSceneInput.activeFocus; radius: 4 }
                        color: panel.editorColors.text
                        placeholderTextColor: panel.editorColors.muted
                        selectionColor: panel.editorColors.accent
                        selectedTextColor: panel.editorColors.onAccent
                    }

                    // Source selector (for source_show / source_hide / source_toggle / source_pulse steps)
                    StudioComboBox {
                        id: stepSourceCombo
                        visible: stepCard.needsSource
                        Layout.fillWidth: true
                        popupZoom: panel.win ? panel.win.uiScale : 1
                        readonly property string savedSource: stepCard.modelData.source || ""
                        readonly property bool hasExtraSaved: savedSource.length > 0 && !stepCard.stepItems.some(it => it.name === savedSource)
                        readonly property var itemNames: [""].concat(stepCard.stepItems.map(it => it.name)).concat(hasExtraSaved ? [savedSource] : [])
                        enabled: panel.editable && itemNames.length > 1
                        model: [itemNames.length > 1 ? panel.tr("studio.obs.selectSourcePrompt", null, "Sélectionner un objet…") : (panel.obsConnected ? panel.tr("studio.obs.noSourcesInScene", null, "Aucun objet dans cette scène") : panel.tr("studio.obs.connectToPickSource", null, "Connecter OBS pour choisir un objet"))]
                            .concat(stepCard.stepItems.map(it => it.name + (it.enabled ? panel.tr("studio.obs.visibleSuffix", null, " · Visible") : panel.tr("studio.obs.hiddenSuffix", null, " · Masqué"))))
                            .concat(hasExtraSaved ? [savedSource + (panel.obsConnected ? panel.tr("studio.obs.missingSuffix", null, " · Introuvable") : panel.tr("studio.obs.offlineSuffix", null, " · Hors ligne"))] : [])
                        currentIndex: {
                            const idx = itemNames.indexOf(savedSource)
                            return idx >= 0 ? idx : 0
                        }
                        onActivated: {
                            const chosen = itemNames[currentIndex] || ""
                            if (chosen.length > 0) panel.updateStep(stepCard.index, {source: chosen})
                        }
                    }

                    // Delay / timer editor (used by delay and source_pulse)
                    ColumnLayout {
                        visible: stepCard.needsDelay
                        Layout.fillWidth: true
                        spacing: 6
                        StudioSmallText {
                            visible: stepCard.stepType === "source_pulse"
                            theme: panel.editorColors
                            text: panel.tr("studio.obs.macroPulseNote", null, "Bascule l’objet, attend le temps choisi, puis bascule à nouveau le même objet.")
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: ObsMacro.delayPresets
                                StudioButton {
                                    required property var modelData
                                    text: modelData.label
                                    highlighted: stepCard.modelData.ms === modelData.ms
                                    onClicked: panel.updateStep(stepCard.index, {ms: modelData.ms})
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            StudioFieldLabel { theme: panel.editorColors; text: stepCard.stepType === "source_pulse" ? panel.tr("studio.obs.macroTimerLabel", null, "Timer (s)") : panel.tr("studio.obs.macroDurationLabel", null, "Durée (s)") }
                            StudioButton {
                                objectName: "obsMacroDelayMinus-" + stepCard.index
                                text: "−0,1"
                                Layout.preferredHeight: 32
                                leftPadding: 6; rightPadding: 6
                                enabled: panel.editable && (Number(stepCard.modelData.ms) || 1000) > ObsMacro.MIN_DELAY_MS
                                Accessible.name: panel.tr("studio.obs.macroMinusAccessible", null, "Réduire de 0,1 seconde")
                                onClicked: panel.updateStep(stepCard.index, {ms: ObsMacro.clampDelayMs((Number(stepCard.modelData.ms) || 1000) - 100)})
                            }
                            TextField {
                                id: delaySecInput
                                objectName: "obsMacroDelayInput-" + stepCard.index
                                Layout.fillWidth: true
                                Layout.minimumWidth: 54
                                horizontalAlignment: TextInput.AlignHCenter
                                placeholderText: panel.tr("studio.obs.macroRangePlaceholder", null, "0,1 à 600")
                                font.pixelSize: 13
                                text: ObsMacro.formatSecondsInput(stepCard.modelData.ms)
                                onEditingFinished: {
                                    const ms = ObsMacro.parseSecondsInput(text)
                                    if (ms !== null && ms !== stepCard.modelData.ms) {
                                        panel.updateStep(stepCard.index, {ms: ms})
                                    } else {
                                        text = ObsMacro.formatSecondsInput(stepCard.modelData.ms)
                                    }
                                }
                                background: StudioControlBackground { owner: delaySecInput; ink: panel.editorColors; down: false; focused: delaySecInput.activeFocus; radius: 4 }
                                color: panel.editorColors.text
                                placeholderTextColor: panel.editorColors.muted
                                selectionColor: panel.editorColors.accent
                                selectedTextColor: panel.editorColors.onAccent
                            }
                            StudioButton {
                                objectName: "obsMacroDelayPlus-" + stepCard.index
                                text: "+0,1"
                                Layout.preferredHeight: 32
                                leftPadding: 6; rightPadding: 6
                                enabled: panel.editable && (Number(stepCard.modelData.ms) || 1000) < ObsMacro.MAX_DELAY_MS
                                Accessible.name: panel.tr("studio.obs.macroPlusAccessible", null, "Augmenter de 0,1 seconde")
                                onClicked: panel.updateStep(stepCard.index, {ms: ObsMacro.clampDelayMs((Number(stepCard.modelData.ms) || 1000) + 100)})
                            }
                        }
                    }
                }
            }
        }
    }

    StudioSmallText {
        theme: panel.editorColors
        text: panel.obsConnected
            ? panel.tr("studio.obs.macroConnectedNote", { count: panel.availableScenes.length }, "OBS connecté · " + panel.availableScenes.length + " scène(s) détectée(s). Un second appui sur la tuile annule une macro en cours.")
            : panel.tr("studio.obs.macroOfflineNote", null, "OBS hors ligne — tu peux composer la séquence manuellement ou connecter OBS dans Comptes → OBS Studio.")
    }

    StudioObsAppearance {
        win: panel.win
        editable: panel.editable
        imagePath: panel.prefs.imagePath || ""
        onImagePathCommitted: path => {
            if (panel.editable && (panel.prefs.imagePath || "") !== path)
                panel.win.store.setPluginSetting(panel.win.selected.wid, ObsMacro.contract, "imagePath", path)
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.streamDeckIcon", null, "Icône Stream Deck") }
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 6
        rowSpacing: 6
        Repeater {
            model: ObsMacro.icons
            StudioButton {
                id: iconChoice
                required property var modelData
                readonly property bool chosen: panel.prefs.icon === modelData.id
                readonly property string relPath: ObsMacro.iconFile(modelData.id)
                readonly property string iconText: panel.tr("studio.obs.icon." + modelData.id, null, modelData.label)
                objectName: "obsMacroIconChoice-" + modelData.id
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: 54
                highlighted: chosen
                text: iconText
                Accessible.name: panel.tr("studio.obs.iconAccessible", { label: iconText }, "Icône " + iconText) + (chosen ? panel.tr("studio.obs.iconSelectedSuffix", null, " — sélectionnée") : "")
                onClicked: panel.setIcon(modelData.id)
                contentItem: ColumnLayout {
                    spacing: 3
                    Item {
                        visible: iconChoice.relPath.length > 0
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        Image {
                            anchors.fill: parent
                            source: iconChoice.relPath ? Qt.resolvedUrl("../widgets/" + iconChoice.relPath) : ""
                            sourceSize: Qt.size(32, 32)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: iconChoice.chosen ? panel.editorColors.accentText : panel.editorColors.text
                                autoPaddingEnabled: false
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: iconChoice.iconText
                        color: iconChoice.chosen ? panel.editorColors.accentText : panel.editorColors.text
                        font.pixelSize: 11
                        font.bold: iconChoice.chosen
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../../core/DeckTarget.js" as Targets
import "../../design" as Design
import "../../design/Tokens.js" as Tokens
import "../../studio" as Studio
import "../../modules/streamdeck" as StreamDeckUI
import "../../modules/camera/ui" as CameraUI
import "Devices.js" as Devices

Item {
    id: page
    required property var studioContext
    required property var screens
    required property string configuredOutput
    required property string configuredStudio
    property string activeDeckOutput: configuredOutput
    property string requestedOutput: activeDeckOutput
    property var activeDisplays: ({})
    property string activeProfileName: ""
    property var setDisplayDeckEnabledReal: null
    property var setDisplayFullscreenReal: null
    property var setDisplayGridReal: null
    property var setDisplayZoomReal: null
    property var setDisplayLabelReal: null
    property var streamDeckDevices: []
    property var streamDeckWorkerStatus: ({ available: false, missing: [], udevWarning: false, error: "" })
    property string selectedStreamDeckSerial: ""
    property var sdRescanReal: null
    property var sdAddVirtualReal: null
    property var sdRemoveVirtualReal: null
    property var sdRemoveOfflineReal: null
    property var sdSetLabelReal: null
    property var sdSetBrightnessReal: null
    property var sdSetEnabledReal: null
    property var sdSetGridReal: null
    property var sdOpenEditorReal: null
    property var confirmDeleteHandler: null
    property var camerasList: []
    property var cameraWorkerStatus: ({ available: false, ready: false, error: "" })
    property string cameraLastError: ""
    property var cameraObsSources: []
    property string cameraPreviewCameraId: ""
    property string cameraPreviewOwnerId: ""
    property string cameraPreviewMode: "none"
    property int cameraPreviewRemainingSec: 0
    property string cameraObsPreviewImageData: ""
    property bool cameraObsConnected: false
    property string selectedCameraId: ""
    property string displaySubTab: "deck"
    onSelectedIsEdgeChanged: {
        if (!selectedIsEdge && (displaySubTab === "display" || displaySubTab === "hardware"))
            displaySubTab = "deck"
    }
    property var camRescanReal: null
    property var camAcquirePreviewReal: null
    property var camReleasePreviewReal: null
    property var camSetPowerReal: null
    property var camSetEnabledReal: null
    property var camQuickDiagnosticReal: null
    property var camRenameReal: null
    property var camSetObsSourceReal: null
    property var camSetAutoReleaseReal: null
    property var camSetPtzTapStepReal: null
    property var camSetPtzHoldStepReal: null
    property var camToggleTrackingReal: null
    property var camSetFramingReal: null
    property var camSetTrackingSpeedReal: null
    property var camSetModeReal: null
    property var camTogglePrivacyReal: null
    property var camToggleGesturesReal: null
    property var camSetGestureMaskReal: null
    property var camCenterPtzReal: null
    property var camStepPtzReal: null
    property var camSetControlReal: null
    property var camResetImageControlsReal: null
    property var camSavePresetReal: null
    property var camRecallPresetReal: null
    property var camRenamePresetReal: null
    property var camOverwritePresetReal: null
    property var camDeletePresetReal: null
    property var camRemoveOfflineReal: null
    readonly property var selectedCameraDevice: {
        if (!selectedCameraId || !Array.isArray(camerasList)) return null
        for (let i = 0; i < camerasList.length; ++i) {
            if (camerasList[i] && camerasList[i].id === selectedCameraId)
                return camerasList[i]
        }
        return null
    }
    function confirmAndRun(target, actionFn) {
        if (typeof actionFn !== "function") return
        if (typeof page.confirmDeleteHandler === "function") {
            page.confirmDeleteHandler(target, actionFn)
        } else {
            actionFn()
        }
    }
    function requestRemoveVirtualStreamDeck(serial) {
        if (!serial || typeof page.sdRemoveVirtualReal !== "function") return
        const found = Array.isArray(page.streamDeckDevices) ? page.streamDeckDevices.find(d => d && d.serial === serial) : null
        const label = found ? (found.label || found.name || serial) : serial
        page.confirmAndRun({
            kind: "device",
            id: serial,
            title: page.tr("devices.confirmDelete.sdVirtualTitle", null, "Supprimer ce Stream Deck virtuel ?"),
            detail: page.tr("devices.confirmDelete.sdVirtualDetail", { name: label }, "Supprimer « " + label + " » ainsi que ses pages et touches configurées dans ce profil ?")
        }, function() {
            page.sdRemoveVirtualReal(serial)
            if (page.selectedStreamDeckSerial === serial) page.selectedStreamDeckSerial = ""
        })
    }
    function requestRemoveOfflineStreamDeck(serial) {
        if (!serial || typeof page.sdRemoveOfflineReal !== "function") return
        const found = Array.isArray(page.streamDeckDevices) ? page.streamDeckDevices.find(d => d && d.serial === serial) : null
        const label = found ? (found.label || found.name || serial) : serial
        page.confirmAndRun({
            kind: "device",
            id: serial,
            title: page.tr("devices.confirmDelete.sdOfflineTitle", null, "Oublier ce Stream Deck hors ligne ?"),
            detail: page.tr("devices.confirmDelete.sdOfflineDetail", { name: label, serial: serial }, "Retirer « " + label + " » (" + serial + ") ainsi que ses pages et touches de ce profil ? Rebrancher l'appareil ou cliquer sur Scanner le redétectera.")
        }, function() {
            page.sdRemoveOfflineReal(serial)
            if (page.selectedStreamDeckSerial === serial) page.selectedStreamDeckSerial = ""
        })
    }
    function requestRemoveOfflineCamera(cid) {
        if (!cid || typeof page.camRemoveOfflineReal !== "function") return
        const found = Array.isArray(page.camerasList) ? page.camerasList.find(c => c && c.id === cid) : null
        const label = found ? (found.label || found.modelName || cid) : cid
        page.confirmAndRun({
            kind: "device",
            id: cid,
            title: page.tr("devices.confirmDelete.camOfflineTitle", null, "Oublier cette caméra hors ligne ?"),
            detail: page.tr("devices.confirmDelete.camOfflineDetail", { name: label }, "Retirer « " + label + " » ainsi que ses presets enregistrés de ce profil ?")
        }, function() {
            page.camRemoveOfflineReal(cid)
            if (page.selectedCameraId === cid) page.selectedCameraId = ""
        })
    }
    readonly property var selectedStreamDeckDevice: {
        if (!selectedStreamDeckSerial || !Array.isArray(streamDeckDevices)) return null
        for (let i = 0; i < streamDeckDevices.length; ++i) {
            if (streamDeckDevices[i] && streamDeckDevices[i].serial === selectedStreamDeckSerial)
                return streamDeckDevices[i]
        }
        return null
    }
    property string renamingOutput: ""
    property var _deckFeedbackSpec: null
    property string deckApplyFeedback: ""
    onDeckApplyFeedbackChanged: if (deckApplyFeedback === "") _deckFeedbackSpec = null
    function setDeckFeedback(key, params, fallbackText) {
        _deckFeedbackSpec = { key: key, params: params || null, fallback: fallbackText }
        deckApplyFeedback = tr(key, params, fallbackText)
    }
    readonly property var colors: studioContext.colors
    readonly property var i18n: studioContext && studioContext.i18n ? studioContext.i18n : null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    onActiveLocaleChanged: {
        if (_deckFeedbackSpec)
            deckApplyFeedback = tr(_deckFeedbackSpec.key, _deckFeedbackSpec.params, _deckFeedbackSpec.fallback)
    }
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function trn(baseKey, count, params, fallbackOne, fallbackOther) {
        void activeLocale
        if (i18n && typeof i18n.tn === "function") return i18n.tn(baseKey, count, params, fallbackOne, fallbackOther)
        const p = Object.assign({ count: count }, params || {})
        return tr(baseKey, p, Math.abs(Number(count)) === 1 ? fallbackOne : fallbackOther)
    }
    readonly property var studioThemeScope: page
    readonly property real studioZoom: studioContext && Number.isFinite(studioContext.zoom) ? studioContext.zoom : 1
    property var probeResult: null
    property string probeState: "idle"
    property bool probeBusy: false
    property bool scanAvailable: true
    readonly property var edge: Devices.combinedEdge(screens, Targets.resolveDeck, probeResult)
    readonly property var probeTarget: edge.target && probeResult && probeResult.status === "resolved"
        && probeResult.target && probeResult.target.name === (edge.target.probeName || edge.target.name) ? probeResult.target : null
    readonly property var niri: probeTarget ? probeTarget.niri : null
    readonly property var display: probeTarget ? (probeTarget.display || probeTarget.niri) : null
    readonly property var edid: probeTarget ? probeTarget.edid : null
    readonly property var ddc: probeTarget ? probeTarget.ddc : null
    readonly property var modes: display && Array.isArray(display.modes) ? display.modes : []
    property bool realAvailable: false
    property string writeState: "idle"
    property var applyReal: null
    property var decideReal: null
    property real draftScale: display && display.scale != null ? display.scale : 1
    property string draftModeId: display && display.currentMode ? display.currentMode : ""
    property int draftResetRevision: 0
    property var ddcDraftDirtyMap: ({})
    property bool deckSectionOpen: true
    property bool displaySectionOpen: true
    property bool hardwareSectionOpen: true
    property bool specsSectionOpen: true
    readonly property bool allSectionsOpen: selectedIsEdge
        ? (deckSectionOpen && displaySectionOpen && hardwareSectionOpen && specsSectionOpen)
        : (deckSectionOpen && specsSectionOpen)
    readonly property var information: {
        void activeLocale
        return Devices.informationRows(edge.target, display, edid, ddc, i18n)
    }
    readonly property var selectedMode: Devices.modeById(modes, display && display.currentMode)
    readonly property var preferredModeObj: Devices.preferredMode(modes)
    readonly property var modeOptions: {
        void activeLocale
        return Devices.modeChoices(modes, display && display.currentMode, i18n)
    }
    readonly property var rotationDegrees: Devices.orientation(display && display.transform)
    readonly property var nextRotationAngle: Devices.nextRotation(rotationDegrees)
    readonly property var rotationGeometry: rotationDegrees === null ? null : Devices.rotationGeometry(
        selectedMode && edge.target ? {capabilities:{width:selectedMode.width,height:selectedMode.height}} : edge.target, rotationDegrees === 270 ? -90 : rotationDegrees)
    readonly property bool canApplyPreferredMode: !!preferredModeObj && !!display && preferredModeObj.id !== display.currentMode && canWrite("mode", preferredModeObj.id, "")
    readonly property bool canQuickRotate: nextRotationAngle !== null && canWrite("rotation", nextRotationAngle, "")
    readonly property bool hasPendingDrafts: (!!display && display.scale != null && Math.abs(draftScale - display.scale) > 0.001)
        || (!!display && !!display.currentMode && draftModeId !== "" && draftModeId !== display.currentMode)
        || Object.keys(ddcDraftDirtyMap).some(k => ddcDraftDirtyMap[k] === true)
        || hasDisplayZoomDraft
    readonly property var ddcFeaturesVisible: ddc ? ddc.features.filter(f => f.kind || f.declared) : []
    readonly property var ddcFeaturesUnconfirmed: ddc ? ddc.features.filter(f => !f.kind && !f.declared) : []
    onProbeTargetChanged: {
        draftScale = display && display.scale != null ? display.scale : 1
        draftModeId = display && display.currentMode ? display.currentMode : ""
        ddcDraftDirtyMap = ({})
    }
    function setDdcDraftDirty(code, dirty) {
        if (!code) return
        const next = Object.assign({}, ddcDraftDirtyMap)
        if (dirty) next[code] = true
        else delete next[code]
        ddcDraftDirtyMap = next
    }
    function resetDrafts() {
        if (!enabled) return false
        draftScale = display && display.scale != null ? display.scale : 1
        draftModeId = display && display.currentMode ? display.currentMode : ""
        draftDisplayZoom = selectedDisplayZoom
        ddcDraftDirtyMap = ({})
        draftResetRevision = draftResetRevision === 2147483647 ? 0 : draftResetRevision + 1
        return true
    }
    function toggleAllSections() {
        const next = !allSectionsOpen
        deckSectionOpen = next
        displaySectionOpen = next
        hardwareSectionOpen = next
        specsSectionOpen = next
    }
    function canWrite(kind, value, code) {
        return enabled && realAvailable && !probeBusy && !!edge.target && Devices.canApply(probeTarget, kind, value, code)
    }
    function write(kind, value, code) {
        return canWrite(kind, value, code) && !!applyReal && applyReal(kind, value, code)
    }
    function setMode(id) { return write("mode", id, "") }
    function setScale(value) { return write("scale", value, "") }
    function setFeature(code, value) { return write("vcp", value, code) }
    function setRotation(degrees) { return write("rotation", degrees, "") }
    function featureValue(feature) { return feature.current }
    property int scanRevision: 0
    readonly property var scanStats: Devices.scanStats(screens)
    readonly property var inventory: Devices.describe(screens, Targets.resolveDeck)
    readonly property var candidate: Targets.resolveDeck("primary", requestedOutput, screens)
    readonly property var predictedStudio: Devices.studioName(requestedOutput, configuredStudio, screens)
    readonly property var checks: Devices.prerequisites(inventory.rows, predictedStudio, candidate)
    readonly property var selectedScreenRow: inventory.rows.find(r => r.name === requestedOutput) || null
    readonly property bool selectedIsEdge: !selectedScreenRow || (!!edge.target && selectedScreenRow.name === edge.target.name)
        || (!!selectedScreenRow.details && selectedScreenRow.details.isEdge === true)
    readonly property bool selectedIsNonTouch: !!selectedScreenRow && Devices.isNonTouchRow(selectedScreenRow)
    readonly property int selectedDisplayZoom: Devices.displayZoomPercent(requestedOutput, activeDisplays, selectedIsEdge)
    property int draftDisplayZoom: 100
    readonly property var selectedRecommendedGrid: Devices.gridForRow(selectedScreenRow, selectedDisplayZoom)
    readonly property var selectedDraftGrid: Devices.gridForRow(selectedScreenRow, draftDisplayZoom)
    readonly property bool hasDisplayZoomDraft: draftDisplayZoom !== selectedDisplayZoom
    Component.onCompleted: draftDisplayZoom = selectedDisplayZoom
    onSelectedDisplayZoomChanged: draftDisplayZoom = selectedDisplayZoom
    readonly property bool selectedDisplayDeckEnabled: Devices.isDisplayDeckEnabled(requestedOutput, activeDisplays, activeDeckOutput)
    readonly property bool selectedDisplayFullscreen: Devices.isDisplayFullscreen(requestedOutput, activeDisplays, selectedIsEdge)
    readonly property var selectedDisplayCfg: Devices.displayConfig(requestedOutput, activeDisplays, selectedRecommendedGrid, selectedIsEdge)
    readonly property int selectedConfiguredCols: selectedDisplayCfg.canvasCols
    readonly property int selectedConfiguredRows: selectedDisplayCfg.canvasRows
    readonly property bool selectedGridDiffers: selectedDisplayCfg.configured && (selectedConfiguredCols !== selectedRecommendedGrid.cols || selectedConfiguredRows !== selectedRecommendedGrid.rows)
    readonly property bool selectedCanAutoFitGrid: enabled && !!setDisplayGridReal && !!selectedScreenRow && selectedGridDiffers && selectedDisplayCfg.widgetCount === 0
    readonly property bool selectedNeedsManualGridFit: selectedGridDiffers && selectedDisplayCfg.widgetCount > 0
    property string lastAutoFitKey: ""
    function maybeAutoFitEmptyGrid() {
        if (!selectedCanAutoFitGrid || !requestedOutput) return false
        const g = selectedRecommendedGrid
        const key = requestedOutput + "|" + g.cols + "x" + g.rows
        if (lastAutoFitKey === key) return false
        lastAutoFitKey = key
        return !!setDisplayGridReal(requestedOutput, g.cols, g.rows)
    }
    onSelectedCanAutoFitGridChanged: if (selectedCanAutoFitGrid) Qt.callLater(maybeAutoFitEmptyGrid)
    onRequestedOutputChanged: {
        draftDisplayZoom = selectedDisplayZoom
        if (selectedCanAutoFitGrid) Qt.callLater(maybeAutoFitEmptyGrid)
    }
    onSelectedRecommendedGridChanged: if (selectedCanAutoFitGrid) Qt.callLater(maybeAutoFitEmptyGrid)
    readonly property var contextualInfo: {
        void activeLocale
        return selectedIsEdge ? information : Devices.screenInformationRows(selectedScreenRow, selectedRecommendedGrid, i18n)
    }
    readonly property int activeDeckCount: inventory.rows.filter(r => r.deck.status === "resolved" && Devices.isDisplayDeckEnabled(r.name, activeDisplays, activeDeckOutput)).length
    enabled: studioContext.active && studioContext.windowVisible
    onActiveDeckOutputChanged: {
        if (activeDeckOutput && !selectedScreenRow) requestedOutput = activeDeckOutput
    }
    function toggleDisplayDeckMode(name, nextEnabled) {
        if (!enabled) return false
        const targetName = typeof name === "string" ? name.trim() : ""
        if (!targetName) return false
        const row = inventory.rows.find(r => r.name === targetName) || null
        if (nextEnabled && (!row || row.deck.status !== "resolved")) {
            setDeckFeedback("devices.feedbackCannotEnable", { name: targetName }, "Impossible d’activer " + targetName + " : sortie absente ou ambiguë.")
            return false
        }
        const rowIsEdge = !!(row && row.details && row.details.isEdge === true)
        const zoom = Devices.displayZoomPercent(targetName, activeDisplays, rowIsEdge)
        const grid = Devices.gridForRow(row, zoom)
        if (setDisplayDeckEnabledReal) {
            const ok = !!setDisplayDeckEnabledReal(targetName, !!nextEnabled, grid.cols, grid.rows)
            if (ok) {
                if (nextEnabled)
                    setDeckFeedback("devices.feedbackDeckOn", { name: targetName, cols: grid.cols, rows: grid.rows }, "Mode Deck activé sur " + targetName + " dans ce profil (grille " + grid.cols + " × " + grid.rows + ").")
                else
                    setDeckFeedback("devices.feedbackDeckOff", { name: targetName }, "Mode Deck désactivé sur " + targetName + " dans ce profil.")
            } else {
                setDeckFeedback("devices.feedbackDeckError", { name: targetName }, "Impossible de modifier le mode Deck pour " + targetName + ".")
            }
            return ok
        }
        return false
    }
    function toggleDisplayFullscreen(name, nextFullscreen) {
        if (!enabled || !setDisplayFullscreenReal) return false
        const targetName = typeof name === "string" ? name.trim() : ""
        if (!targetName) return false
        const row = inventory.rows.find(r => r.name === targetName) || null
        const rowIsEdge = !!(row && row.details && row.details.isEdge === true)
        const zoom = Devices.displayZoomPercent(targetName, activeDisplays, rowIsEdge)
        const grid = Devices.gridForRow(row, zoom)
        const ok = !!setDisplayFullscreenReal(targetName, !!nextFullscreen, grid.cols, grid.rows)
        if (ok) {
            if (nextFullscreen)
                setDeckFeedback("devices.feedbackFullscreenOn", { name: targetName }, targetName + " basculé en mode plein écran.")
            else
                setDeckFeedback("devices.feedbackFullscreenOff", { name: targetName }, targetName + " basculé en mode fenêtre redimensionnable.")
        }
        return ok
    }
    function applyDisplayZoom(zoomPercent) {
        if (!enabled || !setDisplayZoomReal || !requestedOutput || !selectedScreenRow) return false
        const z = Devices.normalizeDisplayZoom(zoomPercent, selectedIsEdge)
        draftDisplayZoom = z
        const grid = Devices.gridForRow(selectedScreenRow, z)
        const ok = !!setDisplayZoomReal(requestedOutput, z, grid.cols, grid.rows)
        if (ok) setDeckFeedback("devices.feedbackZoom", { name: requestedOutput, zoom: z, cols: grid.cols, rows: grid.rows }, "Zoom de " + requestedOutput + " réglé à " + z + " % (grille " + grid.cols + " × " + grid.rows + ").")
        return ok
    }
    function fitDisplayGridToSelected() {
        if (!enabled || !setDisplayGridReal || !requestedOutput) return false
        const g = selectedRecommendedGrid
        const ok = !!setDisplayGridReal(requestedOutput, g.cols, g.rows)
        if (ok) setDeckFeedback("devices.feedbackGridFit", { name: requestedOutput, cols: g.cols, rows: g.rows, w: g.cols * 20, h: g.rows * 20 }, "Espace Deck de " + requestedOutput + " ajusté à " + g.cols + " × " + g.rows + " (" + (g.cols * 20) + " × " + (g.rows * 20) + " px logiques).")
        return ok
    }
    function startRenameDisplay(name) {
        if (!enabled || !setDisplayLabelReal) return false
        const targetName = typeof name === "string" ? name.trim() : ""
        if (!targetName) return false
        renamingOutput = targetName
        return true
    }
    function cancelRenameDisplay() {
        renamingOutput = ""
    }
    function renameDisplay(name, nextLabel) {
        if (!enabled || !setDisplayLabelReal) return false
        const targetName = typeof name === "string" ? name.trim() : ""
        if (!targetName) return false
        const row = inventory.rows.find(r => r.name === targetName) || null
        const rowIsEdge = !!(row && row.details && row.details.isEdge === true)
        const zoom = Devices.displayZoomPercent(targetName, activeDisplays, rowIsEdge)
        const grid = Devices.gridForRow(row, zoom)
        let cleaned = Devices.cleanDisplayLabel(nextLabel)
        if (cleaned === targetName) cleaned = ""
        const ok = !!setDisplayLabelReal(targetName, cleaned, grid.cols, grid.rows)
        if (ok) {
            renamingOutput = ""
            if (cleaned)
                setDeckFeedback("devices.feedbackRenamed", { name: targetName, label: cleaned }, targetName + " renommé en « " + cleaned + " ».")
            else
                setDeckFeedback("devices.feedbackRenameCleared", { name: targetName }, "Nom par défaut rétabli pour " + targetName + ".")
        }
        return ok
    }

    function choose(name) {
        if (!enabled) return false
        const deck = Targets.resolveDeck("primary", name, screens)
        if (!deck || deck.status !== "resolved") return false
        selectedStreamDeckSerial = ""
        selectedCameraId = ""
        requestedOutput = name
        return true
    }

    function requestScan() {
        if (!enabled || !scanAvailable || probeBusy) return false
        scanRevision = scanRevision === 2147483647 ? 0 : scanRevision + 1
        return true
    }

    component SectionRule: Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        implicitHeight: 1
        color: page.colors.border
    }

    component StatusBadge: Rectangle {
        id: badge
        property string label: ""
        property string tone: "muted"
        radius: 10
        implicitWidth: badgeText.implicitWidth + 14
        implicitHeight: 22
        color: tone === "accent" ? page.colors.selected : page.colors.surface
        border.width: 1
        border.color: tone === "accent" ? page.colors.accent : page.colors.border
        Text {
            id: badgeText
            anchors.centerIn: parent
            text: badge.label
            color: badge.tone === "accent" ? page.colors.accentText : page.colors.muted
            font.pixelSize: 11
            font.bold: true
            textFormat: Text.PlainText
        }
    }

    component QuickActionButton: Button {
        id: quickBtn
        required property string iconFile
        required property string tip
        property bool activeHighlight: false
        readonly property color glyphColor: !enabled ? page.colors.disabled
            : (activeHighlight || highlighted) ? page.colors.accentText : page.colors.text
        Layout.fillWidth: true
        Layout.minimumHeight: 44
        implicitWidth: 44
        implicitHeight: 44
        padding: 0
        hoverEnabled: true
        Accessible.name: tip
        background: Studio.StudioControlBackground {
            owner: quickBtn
            ink: page.colors
            selected: quickBtn.activeHighlight || quickBtn.highlighted
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 18
                height: 18
                source: Qt.resolvedUrl("icons/" + quickBtn.iconFile)
                sourceSize: Qt.size(36, 36)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: quickBtn.visible
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: quickBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        ToolTip {
            id: quickTip
            visible: quickBtn.hovered && quickBtn.tip.length > 0
            delay: 250
            text: quickBtn.tip
            background: Rectangle {
                color: page.colors.panel
                border.width: 1
                border.color: page.colors.accent
                radius: 6
            }
            contentItem: Text {
                text: quickTip.text
                color: page.colors.text
                font.pixelSize: Math.round(12 * page.studioZoom)
                font.bold: true
                textFormat: Text.PlainText
            }
        }
    }

    component SectionCard: Design.EdgeSurface {
        id: card
        property string title: ""
        property string subtitle: ""
        property string badgeText: ""
        property string badgeTone: "muted"
        property bool expanded: true
        signal toggleRequested()
        default property alias content: sectionBody.data
        Layout.fillWidth: true
        implicitHeight: cardLayout.implicitHeight
        radius: Tokens.cardRadius
        color: page.colors.panel
        border.color: page.colors.border

        ColumnLayout {
            id: cardLayout
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0

            Button {
                id: cardHeader
                Layout.fillWidth: true
                implicitHeight: 46
                leftPadding: 14
                rightPadding: 14
                topPadding: 8
                bottomPadding: 8
                hoverEnabled: true
                Accessible.name: card.title + (card.expanded ? page.tr("devices.foldCollapseSuffix", null, " — replier") : page.tr("devices.foldExpandSuffix", null, " — déplier"))
                onClicked: card.toggleRequested()
                background: Rectangle {
                    radius: Tokens.cardRadius
                    color: cardHeader.down ? page.colors.pressed : cardHeader.hovered ? page.colors.hover : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: card.title
                            color: page.colors.text
                            font.pixelSize: 15
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: card.subtitle.length > 0
                            text: card.subtitle
                            color: page.colors.muted
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }
                    StatusBadge {
                        visible: card.badgeText.length > 0
                        label: card.badgeText
                        tone: card.badgeTone
                    }
                    Text {
                        text: "›"
                        color: card.expanded ? page.colors.accentText : page.colors.muted
                        font.pixelSize: 16
                        font.bold: true
                        Layout.preferredWidth: 16
                        horizontalAlignment: Text.AlignHCenter
                        rotation: card.expanded ? 90 : 0
                        Behavior on rotation { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                visible: card.expanded
                color: page.colors.border
            }

            ColumnLayout {
                id: sectionBody
                Layout.fillWidth: true
                Layout.margins: 14
                visible: card.expanded
                spacing: 12
            }
        }
    }

    RowLayout {
        id: mainColumns
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: confirmation.visible ? confirmation.top : parent.bottom
        anchors.bottomMargin: confirmation.visible ? 10 : 0
        spacing: 12

        // Column 1: Quick actions bar + ALL detected displays list (bordered card style)
        Rectangle {
            id: leftRail
            objectName: "devicesLeftRail"
            Layout.preferredWidth: 320
            Layout.minimumWidth: 280
            Layout.maximumWidth: 380
            Layout.fillHeight: true
            radius: Tokens.cardRadius
            color: page.colors.panel
            border.width: 1
            border.color: page.colors.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                ScrollView {
                    id: devicesListScroll
                    objectName: "devicesLeftListScroll"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: Math.max(0, devicesListScroll.availableWidth - 6)
                        spacing: 12

                        // Group card 1: Displays & Decks (GlobalSettings card style)
                        Rectangle {
                            objectName: "devicesNavGroupScreens"
                            Layout.fillWidth: true
                            implicitHeight: screensGroupCol.implicitHeight + 16
                            radius: 10
                            color: page.colors.bg
                            border.width: 1
                            border.color: page.colors.border

                            ColumnLayout {
                                id: screensGroupCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4
                                    Layout.rightMargin: 4
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.detectedHeading", null, "ÉCRANS DÉTECTÉS").toUpperCase()
                                        color: page.colors.accentText
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        textFormat: Text.PlainText
                                    }
                                    StatusBadge {
                                        visible: page.activeDeckCount > 0
                                        label: page.trn("devices.deckCount", page.activeDeckCount, null, "{count} Deck", "{count} Decks")
                                        tone: "accent"
                                    }
                                    Rectangle {
                                        implicitWidth: 22
                                        implicitHeight: 18
                                        radius: 9
                                        color: page.colors.surface
                                        border.width: 1
                                        border.color: page.colors.border
                                        Text {
                                            anchors.centerIn: parent
                                            text: String(page.inventory.rows.length)
                                            color: page.colors.muted
                                            font.pixelSize: 10
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }
                                    Studio.StudioButton {
                                        objectName: "displaysSectionRescanBtn"
                                        text: page.probeBusy
                                            ? page.tr("devices.scanBusyShort", null, "…")
                                            : page.tr("streamdeck.rescan", null, "Scanner")
                                        implicitHeight: 24
                                        font.pixelSize: 11
                                        enabled: page.scanAvailable && !page.probeBusy
                                        onClicked: page.requestScan()
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 1
                                    color: page.colors.border
                                    opacity: 0.65
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: !page.inventory.rows.length
                                    text: page.tr("devices.noQtDisplay", null, "Aucun écran détecté par Qt.")
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                }

                        Repeater {
                            model: page.inventory.rows
                            delegate: Studio.StudioDeviceCard {
                                id: screenCard
                                required property var modelData
                                colors: page.colors
                                isSelected: !page.selectedStreamDeckDevice && !page.selectedCameraDevice && page.requestedOutput === modelData.name
                                isEnabled: isDeckOn
                                hovered: screenCardButton.hovered
                                pressed: screenCardButton.down
                                readonly property bool isEdgeScreen: !!modelData.details && modelData.details.isEdge === true
                                readonly property bool isDeckOn: Devices.isDisplayDeckEnabled(modelData.name, page.activeDisplays, page.activeDeckOutput)
                                readonly property int cardZoom: Devices.displayZoomPercent(modelData.name, page.activeDisplays, isEdgeScreen)
                                readonly property var recGrid: Devices.gridForRow(modelData, cardZoom)
                                readonly property var dispCfg: Devices.displayConfig(modelData.name, page.activeDisplays, recGrid, isEdgeScreen)
                                readonly property string customLabel: Devices.displayLabel(modelData.name, page.activeDisplays)
                                readonly property bool hasCustomLabel: customLabel.length > 0
                                readonly property string displayTitle: hasCustomLabel ? customLabel : modelData.name
                                readonly property bool isRenaming: page.renamingOutput === modelData.name
                                Layout.fillWidth: true
                                Layout.minimumHeight: 112
                                implicitHeight: Math.max(112, entry.implicitHeight + 24)

                                AbstractButton {
                                    id: screenCardButton
                                    objectName: "choose_" + screenCard.modelData.name
                                    readonly property var editorColors: page.colors
                                    anchors.fill: parent
                                    z: 0
                                    hoverEnabled: true
                                    enabled: screenCard.modelData.deck.status === "resolved"
                                    Accessible.name: page.tr("devices.selectDisplayAccessible", { name: screenCard.displayTitle }, "Sélectionner " + screenCard.displayTitle)
                                    onClicked: {
                                        if (page.renamingOutput && page.renamingOutput !== screenCard.modelData.name)
                                            page.cancelRenameDisplay()
                                        page.choose(screenCard.modelData.name)
                                        viewport.contentY = 0
                                    }
                                    HoverHandler {
                                        cursorShape: screenCardButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    }
                                }

                                ColumnLayout {
                                    id: entry
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    z: 1
                                    spacing: 7

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: !screenCard.isRenaming
                                        spacing: 6

                                        Text {
                                            objectName: "screenCardName_" + screenCard.modelData.name
                                            Layout.fillWidth: true
                                            text: screenCard.displayTitle + (screenCard.modelData.count > 1 ? " (" + screenCard.modelData.count + ")" : "")
                                            color: screenCard.isSelected ? page.colors.accentText : page.colors.text
                                            font.pixelSize: 15
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }

                                        Button {
                                            id: renameDisplayBtn
                                            objectName: "renameDisplayBtn_" + screenCard.modelData.name
                                            visible: screenCard.modelData.deck.status === "resolved"
                                            enabled: page.enabled && !!page.setDisplayLabelReal
                                            Layout.preferredWidth: 26
                                            Layout.preferredHeight: 26
                                            implicitWidth: 26
                                            implicitHeight: 26
                                            padding: 0
                                            hoverEnabled: true
                                            focusPolicy: Qt.NoFocus
                                            Accessible.name: page.tr("devices.renameTip", null, "Renommer le périphérique")
                                            onClicked: {
                                                page.choose(screenCard.modelData.name)
                                                page.startRenameDisplay(screenCard.modelData.name)
                                            }
                                            background: Rectangle {
                                                radius: 6
                                                color: renameDisplayBtn.down ? page.colors.pressed
                                                    : renameDisplayBtn.hovered ? page.colors.hover : "transparent"
                                                border.width: renameDisplayBtn.hovered ? 1 : 0
                                                border.color: page.colors.border
                                            }
                                            contentItem: Item {
                                                Image {
                                                    anchors.centerIn: parent
                                                    width: 14
                                                    height: 14
                                                    source: Qt.resolvedUrl("../../studio/icons/actions/edit.svg")
                                                    sourceSize: Qt.size(28, 28)
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    layer.enabled: renameDisplayBtn.visible
                                                    layer.effect: MultiEffect {
                                                        colorization: 1
                                                        colorizationColor: !renameDisplayBtn.enabled ? page.colors.disabled
                                                            : renameDisplayBtn.hovered ? page.colors.accentText : page.colors.muted
                                                        autoPaddingEnabled: false
                                                    }
                                                }
                                            }
                                            HoverHandler {
                                                cursorShape: renameDisplayBtn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            }
                                            ToolTip {
                                                id: renameTip
                                                visible: renameDisplayBtn.hovered
                                                delay: 250
                                                text: page.tr("devices.renameTip", null, "Renommer le périphérique")
                                                background: Rectangle {
                                                    color: page.colors.panel
                                                    border.width: 1
                                                    border.color: page.colors.accent
                                                    radius: 6
                                                }
                                                contentItem: Text {
                                                    text: renameTip.text
                                                    color: page.colors.text
                                                    font.pixelSize: Math.round(12 * page.studioZoom)
                                                    font.bold: true
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                        }

                                        StatusBadge {
                                            visible: screenCard.isDeckOn
                                            label: screenCard.dispCfg.fullscreen ? page.tr("devices.badgeDeck", null, "Deck") : page.tr("devices.badgeWindow", null, "Fenêtre")
                                            tone: "accent"
                                        }
                                        StatusBadge {
                                            label: screenCard.isEdgeScreen ? page.tr("devices.badgeEdge", null, "Edge") : page.tr("devices.badgeNonTouch", null, "Non tactile")
                                            tone: screenCard.isEdgeScreen ? "accent" : "muted"
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: screenCard.isRenaming
                                        spacing: 4

                                        TextField {
                                            id: renameDisplayInput
                                            objectName: "renameDisplayInput_" + screenCard.modelData.name
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            font.pixelSize: 13
                                            color: page.colors.text
                                            placeholderText: screenCard.modelData.name
                                            placeholderTextColor: page.colors.muted
                                            maximumLength: Devices.DISPLAY_LABEL_MAX
                                            selectByMouse: true
                                            leftPadding: 8
                                            rightPadding: 8
                                            topPadding: 4
                                            bottomPadding: 4
                                            background: Rectangle {
                                                radius: 6
                                                color: page.colors.panel
                                                border.width: 1
                                                border.color: renameDisplayInput.activeFocus ? page.colors.accent : page.colors.border
                                            }
                                            onVisibleChanged: {
                                                if (visible) {
                                                    text = screenCard.customLabel || screenCard.modelData.name
                                                    forceActiveFocus()
                                                    selectAll()
                                                }
                                            }
                                            Keys.onReturnPressed: page.renameDisplay(screenCard.modelData.name, text)
                                            Keys.onEnterPressed: page.renameDisplay(screenCard.modelData.name, text)
                                            Keys.onEscapePressed: page.cancelRenameDisplay()
                                        }

                                        Button {
                                            id: renameConfirmBtn
                                            objectName: "renameDisplayConfirm_" + screenCard.modelData.name
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            padding: 0
                                            hoverEnabled: true
                                            focusPolicy: Qt.NoFocus
                                            Accessible.name: page.tr("devices.renameConfirmTip", null, "Valider le nom")
                                            onClicked: page.renameDisplay(screenCard.modelData.name, renameDisplayInput.text)
                                            background: Rectangle {
                                                radius: 6
                                                color: renameConfirmBtn.down ? page.colors.pressed
                                                    : renameConfirmBtn.hovered ? page.colors.selected : page.colors.panel
                                                border.width: 1
                                                border.color: page.colors.accent
                                            }
                                            contentItem: Item {
                                                Image {
                                                    anchors.centerIn: parent
                                                    width: 13
                                                    height: 13
                                                    source: Qt.resolvedUrl("../../studio/icons/actions/check.svg")
                                                    sourceSize: Qt.size(26, 26)
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    layer.enabled: renameConfirmBtn.visible
                                                    layer.effect: MultiEffect {
                                                        colorization: 1
                                                        colorizationColor: page.colors.accentText
                                                        autoPaddingEnabled: false
                                                    }
                                                }
                                            }
                                        }

                                        Button {
                                            id: renameCancelBtn
                                            objectName: "renameDisplayCancel_" + screenCard.modelData.name
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            padding: 0
                                            hoverEnabled: true
                                            focusPolicy: Qt.NoFocus
                                            Accessible.name: page.tr("devices.renameCancelTip", null, "Annuler")
                                            onClicked: page.cancelRenameDisplay()
                                            background: Rectangle {
                                                radius: 6
                                                color: renameCancelBtn.down ? page.colors.pressed
                                                    : renameCancelBtn.hovered ? page.colors.hover : page.colors.panel
                                                border.width: 1
                                                border.color: page.colors.border
                                            }
                                            contentItem: Text {
                                                text: "×"
                                                color: page.colors.muted
                                                font.pixelSize: 15
                                                font.bold: true
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        readonly property string modelText: screenCard.modelData.details ? (screenCard.modelData.details.model || "") : ""
                                        visible: screenCard.hasCustomLabel || modelText.length > 0
                                        text: screenCard.hasCustomLabel
                                            ? (modelText.length > 0 ? screenCard.modelData.name + " · " + modelText : screenCard.modelData.name)
                                            : modelText
                                        color: screenCard.isEdgeScreen ? page.colors.accentText : page.colors.text
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignLeft | Qt.AlignBottom
                                            color: page.colors.muted
                                            font.pixelSize: 11
                                            text: (Devices.shortDimensions(screenCard.modelData.deck.target) || Devices.status(screenCard.modelData.deck, page.i18n))
                                                  + " · " + page.tr("devices.cardGrid", { cols: screenCard.dispCfg.canvasCols, rows: screenCard.dispCfg.canvasRows }, "grille " + screenCard.dispCfg.canvasCols + "×" + screenCard.dispCfg.canvasRows)
                                                  + (screenCard.dispCfg.configured
                                                     ? "\n" + page.tr("devices.cardConfigured", { pages: screenCard.dispCfg.pageCount, widgets: screenCard.dispCfg.widgetCount }, screenCard.dispCfg.pageCount + " page(s) · " + screenCard.dispCfg.widgetCount + " widget(s)")
                                                     : (screenCard.modelData.name === page.activeDeckOutput ? "" : "\n" + page.tr("devices.cardEmpty", null, "Vide (0 page · 0 widget)")))
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                        }

                                        Studio.StudioSwitch {
                                            id: cardDeckSwitch
                                            objectName: "cardDeckSwitch_" + screenCard.modelData.name
                                            Layout.fillWidth: false
                                            Layout.preferredWidth: 46
                                            Layout.alignment: Qt.AlignRight | Qt.AlignBottom
                                            implicitWidth: 46
                                            spacing: 0
                                            text: ""
                                            checked: screenCard.isDeckOn
                                            enabled: page.enabled && screenCard.modelData.deck.status === "resolved" && !!page.setDisplayDeckEnabledReal
                                            Accessible.name: page.tr("devices.enableDeckSwitch", { name: screenCard.displayTitle }, "Activer « " + screenCard.displayTitle + " » en mode Deck")
                                            onToggled: page.toggleDisplayDeckMode(screenCard.modelData.name, checked)
                                            ToolTip {
                                                id: cardDeckSwitchTip
                                                visible: cardDeckSwitch.hovered
                                                delay: 250
                                                text: page.tr("devices.cardDeckSwitchTip", { name: screenCard.displayTitle }, "Activer / désactiver le mode Deck pour " + screenCard.displayTitle)
                                                background: Rectangle {
                                                    color: page.colors.panel
                                                    border.width: 1
                                                    border.color: page.colors.accent
                                                    radius: 6
                                                }
                                                contentItem: Text {
                                                    text: cardDeckSwitchTip.text
                                                    color: page.colors.text
                                                    font.pixelSize: Math.round(12 * page.studioZoom)
                                                    font.bold: true
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: page.inventory.unnamed > 0
                            text: page.tr("devices.unnamedDisplays", { count: page.inventory.unnamed }, page.inventory.unnamed + " écran(s) sans nom exploitable.")
                            color: page.colors.muted
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                            }
                        }

                        StreamDeckUI.StreamDeckDevicesSection {
                            Layout.fillWidth: true
                            colors: page.colors
                            i18n: page.i18n
                            zoom: page.studioZoom
                            devices: page.streamDeckDevices
                            selectedSerial: page.selectedStreamDeckSerial
                            workerStatus: page.streamDeckWorkerStatus
                            onDeviceSelected: serial => {
                                page.renamingOutput = ""
                                page.selectedCameraId = ""
                                page.selectedStreamDeckSerial = serial
                            }
                            onRescanRequested: if (typeof page.sdRescanReal === "function") page.sdRescanReal()
                            onAddVirtualRequested: modelId => {
                                if (typeof page.sdAddVirtualReal === "function") {
                                    const s = page.sdAddVirtualReal(modelId, "")
                                    if (s) page.selectedStreamDeckSerial = s
                                }
                            }
                            onRemoveVirtualRequested: serial => page.requestRemoveVirtualStreamDeck(serial)
                            onRemoveOfflineRequested: serial => page.requestRemoveOfflineStreamDeck(serial)
                            onToggleEnabledRequested: (serial, en) => {
                                if (typeof page.sdSetEnabledReal === "function") page.sdSetEnabledReal(serial, en)
                            }
                            onRenameRequested: (serial, label) => {
                                if (typeof page.sdSetLabelReal === "function") page.sdSetLabelReal(serial, label)
                            }
                        }

                        CameraUI.CameraDevicesSection {
                            Layout.fillWidth: true
                            colors: page.colors
                            i18n: page.i18n
                            zoom: page.studioZoom
                            cameras: page.camerasList
                            selectedCameraId: page.selectedCameraId
                            workerStatus: page.cameraWorkerStatus
                            onCameraSelected: cid => {
                                page.renamingOutput = ""
                                page.selectedStreamDeckSerial = ""
                                page.selectedCameraId = cid
                            }
                            onRescanRequested: if (typeof page.camRescanReal === "function") page.camRescanReal()
                            onToggleEnabledRequested: (cid, en) => {
                                if (typeof page.camSetEnabledReal === "function") page.camSetEnabledReal(cid, en)
                            }
                            onRenameRequested: (cid, lbl) => {
                                if (typeof page.camRenameReal === "function") page.camRenameReal(cid, lbl)
                            }
                        }
                    }
                }

                SectionRule {}

                Studio.StudioButton {
                    objectName: "scanDevices"
                    Layout.fillWidth: true
                    Layout.minimumHeight: 44
                    text: page.probeBusy
                        ? page.tr("devices.scanBusy", null, "Scan en cours…")
                        : page.tr("devices.scanAllButton", null, "Scanner tous les périphériques")
                    highlighted: page.scanAvailable && !page.probeBusy && !page.probeResult
                    enabled: (page.scanAvailable && !page.probeBusy) || typeof page.sdRescanReal === "function" || typeof page.camRescanReal === "function"
                    onClicked: {
                        if (page.scanAvailable && !page.probeBusy) page.requestScan()
                        if (typeof page.sdRescanReal === "function") page.sdRescanReal()
                        if (typeof page.camRescanReal === "function") page.camRescanReal()
                    }
                }

                // Compact live status footer in left rail
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        objectName: "edgeStatus"
                        Layout.fillWidth: true
                        text: {
                            void page.activeLocale
                            return Devices.scanStatus(page.scanStats, page.edge, page.i18n)
                        }
                        color: page.edge.status === "resolved" ? page.colors.accentText : page.colors.muted
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "scanSummary"
                        Layout.fillWidth: true
                        text: page.tr("devices.qtDetected", { count: page.scanStats.connected }, page.scanStats.connected + " écran(s) détecté(s) par Qt")
                              + (page.scanStats.unknownModels ? page.tr("devices.unknownModels", { count: page.scanStats.unknownModels }, " · " + page.scanStats.unknownModels + " modèle(s) inconnu(s)") : "")
                              + (page.scanStats.unavailable ? page.tr("devices.unavailableEntries", { count: page.scanStats.unavailable }, " · " + page.scanStats.unavailable + " entrée(s) indisponible(s)") : "")
                        color: page.colors.muted
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "probeStatus"
                        Layout.fillWidth: true
                        text: page.writeState === "applying" ? page.tr("devices.probeApplying", null, "Vérification et application du réglage réel…")
                              : page.writeState === "restoring" ? page.tr("devices.probeRestoring", null, "Restauration en cours…")
                              : page.writeState === "confirming" ? page.tr("devices.probeConfirming", null, "Confirmation en cours…")
                              : page.probeBusy ? page.tr("devices.probeBusy", null, "Lecture des écrans, EDID et DDC/CI en cours… (jusqu’à 55 s)")
                              : page.probeState === "unavailable" ? page.tr("devices.probeUnavailable", null, "Service Périphériques indisponible. Redémarrer EdgeDeck.")
                              : page.probeState === "timeout" ? page.tr("devices.probeTimeout", null, "Délai dépassé. Relancer le scan.")
                              : page.probeState === "error" ? page.tr("devices.probeError", null, "Lecture matérielle indisponible. Relancer le scan.")
                              : page.probeState === "scheduled" ? page.tr("devices.probeScheduled", null, "Scan automatique imminent…")
                              : page.probeResult ? page.tr("devices.probeSummary", {
                                    backend: page.probeResult.displayBackend || page.tr("devices.probeCompositor", null, "Compositeur"),
                                    display: Devices.sourceLabel(page.probeResult.sources.display || page.probeResult.sources.niri, page.i18n),
                                    edid: Devices.sourceLabel(page.probeResult.sources.edid, page.i18n),
                                    ddc: Devices.sourceLabel(page.probeResult.sources.ddc, page.i18n)
                                }, (page.probeResult.displayBackend || "Compositeur") + " : "
                                  + Devices.sourceLabel(page.probeResult.sources.display || page.probeResult.sources.niri, page.i18n)
                                  + " · EDID : " + Devices.sourceLabel(page.probeResult.sources.edid, page.i18n)
                                  + " · DDC/CI : " + Devices.sourceLabel(page.probeResult.sources.ddc, page.i18n))
                              : page.tr("devices.probeIdle", null, "Scan détaillé non lancé. Seules les données Qt sont disponibles.")
                        color: page.colors.muted
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // Column 2: Contextual configuration for the selected Stream Deck
        StreamDeckUI.StreamDeckHardwarePanel {
            visible: !!page.selectedStreamDeckDevice
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            colors: page.colors
            i18n: page.i18n
            device: page.selectedStreamDeckDevice
            workerStatus: page.streamDeckWorkerStatus
            deckPixelWidth: {
                const list = Array.isArray(page.screens) ? page.screens : []
                const hit = list.find(s => s && s.name === page.activeDeckOutput) || list[0]
                return (hit && hit.width > 0) ? Math.round(hit.width) : 2560
            }
            deckPixelHeight: {
                const list = Array.isArray(page.screens) ? page.screens : []
                const hit = list.find(s => s && s.name === page.activeDeckOutput) || list[0]
                return (hit && hit.height > 0) ? Math.round(hit.height) : 720
            }
            onRenameRequested: (serial, label) => { if (typeof page.sdSetLabelReal === "function") page.sdSetLabelReal(serial, label) }
            onBrightnessChanged: (serial, b) => { if (typeof page.sdSetBrightnessReal === "function") page.sdSetBrightnessReal(serial, b) }
            onGridChanged: (serial, cols, rows) => { if (typeof page.sdSetGridReal === "function") page.sdSetGridReal(serial, cols, rows) }
            onToggleEnabledRequested: (serial, en) => { if (typeof page.sdSetEnabledReal === "function") page.sdSetEnabledReal(serial, en) }
            onConfigureKeysRequested: serial => { if (typeof page.sdOpenEditorReal === "function") page.sdOpenEditorReal(serial) }
            onRemoveVirtualRequested: serial => page.requestRemoveVirtualStreamDeck(serial)
            onRemoveOfflineRequested: serial => page.requestRemoveOfflineStreamDeck(serial)
            onRescanRequested: if (typeof page.sdRescanReal === "function") page.sdRescanReal()
        }

        // Column 2: Contextual configuration for the selected Camera
        CameraUI.CameraHardwarePanel {
            visible: !!page.selectedCameraDevice && !page.selectedStreamDeckDevice
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            colors: page.colors
            i18n: page.i18n
            zoom: page.studioZoom
            camera: page.selectedCameraDevice
            obsSources: page.cameraObsSources
            lastError: page.cameraLastError
            previewCameraId: page.cameraPreviewCameraId
            previewOwnerId: page.cameraPreviewOwnerId
            previewMode: page.cameraPreviewMode
            previewRemainingSec: page.cameraPreviewRemainingSec
            obsPreviewImageData: page.cameraObsPreviewImageData
            obsConnected: page.cameraObsConnected
            onRenameRequested: (cid, lbl) => { if (typeof page.camRenameReal === "function") page.camRenameReal(cid, lbl) }
            onObsSourceChanged: (cid, src) => { if (typeof page.camSetObsSourceReal === "function") page.camSetObsSourceReal(cid, src) }
            onAutoReleaseChanged: (cid, sec) => { if (typeof page.camSetAutoReleaseReal === "function") page.camSetAutoReleaseReal(cid, sec) }
            onPtzTapStepChanged: (cid, pct) => { if (typeof page.camSetPtzTapStepReal === "function") page.camSetPtzTapStepReal(cid, pct) }
            onPtzHoldStepChanged: (cid, pct) => { if (typeof page.camSetPtzHoldStepReal === "function") page.camSetPtzHoldStepReal(cid, pct) }
            onRescanRequested: if (typeof page.camRescanReal === "function") page.camRescanReal()
            onAcquirePreviewRequested: (cid, owner, mode) => { if (typeof page.camAcquirePreviewReal === "function") page.camAcquirePreviewReal(cid, owner, mode) }
            onReleasePreviewRequested: cid => { if (typeof page.camReleasePreviewReal === "function") page.camReleasePreviewReal(cid) }
            onPowerToggled: (cid, powerOn) => { if (typeof page.camSetPowerReal === "function") page.camSetPowerReal(cid, powerOn) }
            onToggleEnabledRequested: (cid, en) => { if (typeof page.camSetEnabledReal === "function") page.camSetEnabledReal(cid, en) }
            onQuickDiagnosticRequested: cid => { if (typeof page.camQuickDiagnosticReal === "function") page.camQuickDiagnosticReal(cid) }
            onToggleTrackingRequested: cid => { if (typeof page.camToggleTrackingReal === "function") page.camToggleTrackingReal(cid) }
            onFramingChanged: (cid, fr) => { if (typeof page.camSetFramingReal === "function") page.camSetFramingReal(cid, fr) }
            onTrackingSpeedChanged: (cid, spd) => { if (typeof page.camSetTrackingSpeedReal === "function") page.camSetTrackingSpeedReal(cid, spd) }
            onModeChanged: (cid, m) => { if (typeof page.camSetModeReal === "function") page.camSetModeReal(cid, m) }
            onTogglePrivacyRequested: cid => { if (typeof page.camTogglePrivacyReal === "function") page.camTogglePrivacyReal(cid) }
            onToggleGesturesRequested: cid => { if (typeof page.camToggleGesturesReal === "function") page.camToggleGesturesReal(cid) }
            onGestureMaskChanged: (cid, mask) => { if (typeof page.camSetGestureMaskReal === "function") page.camSetGestureMaskReal(cid, mask) }
            onCenterPtzRequested: cid => { if (typeof page.camCenterPtzReal === "function") page.camCenterPtzReal(cid) }
            onStepPtzRequested: (cid, axis, delta) => { if (typeof page.camStepPtzReal === "function") page.camStepPtzReal(cid, axis, delta) }
            onSetControlRequested: (cid, ctrl, val) => { if (typeof page.camSetControlReal === "function") page.camSetControlReal(cid, ctrl, val) }
            onResetImageControlsRequested: cid => { if (typeof page.camResetImageControlsReal === "function") page.camResetImageControlsReal(cid) }
            onSavePresetRequested: (cid, name) => { if (typeof page.camSavePresetReal === "function") page.camSavePresetReal(cid, name) }
            onRecallPresetRequested: (cid, pid) => { if (typeof page.camRecallPresetReal === "function") page.camRecallPresetReal(cid, pid) }
            onRenamePresetRequested: (cid, pid, name) => { if (typeof page.camRenamePresetReal === "function") page.camRenamePresetReal(cid, pid, name) }
            onOverwritePresetRequested: (cid, pid) => { if (typeof page.camOverwritePresetReal === "function") page.camOverwritePresetReal(cid, pid) }
            onDeletePresetRequested: (cid, pid) => { if (typeof page.camDeletePresetReal === "function") page.camDeletePresetReal(cid, pid) }
            onRemoveOfflineRequested: cid => page.requestRemoveOfflineCamera(cid)
        }

        // Column 2: Contextual configuration for the selected display
        ColumnLayout {
            visible: !page.selectedStreamDeckDevice && !page.selectedCameraDevice
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            spacing: 10

            // Modern contextual header bar for the currently selected display (title + tags below, zero redundant text)
            Design.EdgeSurface {
                Layout.fillWidth: true
                implicitHeight: headerCol.implicitHeight + 28
                radius: Tokens.cardRadius
                color: page.colors.panel
                border.color: page.colors.border

                ColumnLayout {
                    id: headerCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Studio.StudioInlineRename {
                        colors: page.colors
                        titleObjectName: "selectedDisplayTitle"
                        editButtonObjectName: "renameSelectedDisplayBtn"
                        readonly property string customLabel: page.selectedScreenRow ? Devices.displayLabel(page.selectedScreenRow.name, page.activeDisplays) : ""
                        displayText: page.selectedScreenRow
                            ? (customLabel.length > 0
                               ? customLabel + " (" + page.selectedScreenRow.name + ")"
                               : (page.selectedScreenRow.details && page.selectedScreenRow.details.model
                                  ? page.selectedScreenRow.details.model + " (" + page.selectedScreenRow.name + ")"
                                  : page.tr("devices.displayTitleFallback", { name: page.selectedScreenRow.name }, "Écran " + page.selectedScreenRow.name)))
                            : (page.edge.target ? page.edge.target.details.model : "Corsair XENEON EDGE")
                        editValue: customLabel
                        placeholderText: page.selectedScreenRow ? page.selectedScreenRow.name : "DP-3"
                        textColor: page.colors.text
                        fontPixelSize: 21
                        canEdit: !!(page.enabled && page.selectedScreenRow && page.setDisplayLabelReal)
                        editTip: page.tr("devices.renameTip", null, "Renommer")
                        saveTip: page.tr("devices.renameConfirmTip", null, "Valider le nom")
                        cancelTip: page.tr("devices.renameCancelTip", null, "Annuler")
                        onCommitted: nextLabel => {
                            if (page.selectedScreenRow) page.renameDisplay(page.selectedScreenRow.name, nextLabel)
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        StatusBadge {
                            label: page.selectedDisplayDeckEnabled ? page.tr("devices.modeDeckActiveBadge", null, "Mode Deck : Actif") : page.tr("devices.modeDeckInactiveBadge", null, "Mode Deck : Inactif")
                            tone: page.selectedDisplayDeckEnabled ? "accent" : "muted"
                        }
                        StatusBadge {
                            visible: !!page.selectedScreenRow
                            label: page.selectedIsNonTouch ? page.tr("devices.nonTouchMouseBadge", null, "Non tactile · souris") : "XENEON EDGE"
                            tone: page.selectedIsNonTouch ? "muted" : "accent"
                        }
                        StatusBadge {
                            visible: page.activeProfileName.length > 0
                            label: page.tr("devices.profileBadge", { name: page.activeProfileName }, "Profil : " + page.activeProfileName)
                            tone: "muted"
                        }
                        StatusBadge {
                            label: page.selectedRecommendedGrid.cols + "×" + page.selectedRecommendedGrid.rows
                            tone: "muted"
                        }
                    }

                    // Keep only non-redundant safety note for XENEON EDGE real hardware settings
                    Text {
                        Layout.fillWidth: true
                        visible: !page.selectedIsNonTouch
                        text: page.realAvailable
                              ? page.tr("devices.headerReal", null, "Réglages réels — confirmation obligatoire (20 s). Les capacités non vérifiées restent en lecture seule.")
                              : page.tr("devices.headerUnavailable", null, "Réglages réels indisponibles dans cet environnement.")
                        color: page.realAvailable ? page.colors.muted : page.colors.muted
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                }
            }

            // Modern segmented sub-tabs bar + quick actions for ALL displays
            Rectangle {
                objectName: "displaySubTabsBar"
                Layout.fillWidth: true
                implicitHeight: displayTabsFlow.implicitHeight + 10
                radius: 10
                color: page.colors.bg
                border.width: 1
                border.color: page.colors.border

                Flow {
                    id: displayTabsFlow
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 5 }
                    spacing: 6

                    Repeater {
                        model: page.selectedIsEdge
                            ? [
                                { key: "deck", label: page.tr("devices.tab.deck", null, "Deck & Espace") },
                                { key: "display", label: page.tr("devices.tab.display", null, "Affichage") },
                                { key: "hardware", label: page.tr("devices.tab.hardware", null, "Matériel (DDC/CI)") },
                                { key: "specs", label: page.tr("devices.tab.specs", null, "Fiche & Diagnostic") }
                              ]
                            : [
                                { key: "deck", label: page.tr("devices.tab.deck", null, "Deck & Espace") },
                                { key: "specs", label: page.tr("devices.tab.specs", null, "Fiche & Diagnostic") }
                              ]
                        delegate: Studio.StudioSegmentedTab {
                            required property var modelData
                            objectName: "displaySubTab_" + modelData.key
                            colors: page.colors
                            height: 44
                            text: modelData.label
                            active: page.displaySubTab === modelData.key
                            onClicked: {
                                page.displaySubTab = modelData.key
                                viewport.contentY = 0
                                if (modelData.key === "hardware" && page.selectedIsEdge && !page.ddc
                                        && !page.probeBusy && page.scanAvailable
                                        && page.probeResult && page.probeResult.sources
                                        && page.probeResult.sources.ddc === "skipped") {
                                    page.requestScan()
                                }
                            }
                        }
                    }

                    // Quick actions available for ALL displays (Edge-specific actions shown when Edge is selected)
                    Row {
                        id: quickActionsBar
                        objectName: "devicesQuickActionsBar"
                        spacing: 4

                        QuickActionButton {
                            objectName: "quickPreferredMode"
                            visible: page.selectedIsEdge
                            width: 44
                            height: 44
                            iconFile: "preferred-mode.svg"
                            enabled: page.canApplyPreferredMode
                            tip: page.preferredModeObj
                                ? page.tr("devices.preferredModeTip", { mode: Devices.modeLabel(page.preferredModeObj, page.i18n) }, "Appliquer le mode préféré (" + Devices.modeLabel(page.preferredModeObj, page.i18n) + ") · confirmation 20 s")
                                : page.tr("devices.preferredModeUnavailable", null, "Mode natif préféré indisponible")
                            onClicked: if (page.preferredModeObj) page.setMode(page.preferredModeObj.id)
                        }
                        QuickActionButton {
                            objectName: "quickRotateNext"
                            visible: page.selectedIsEdge
                            width: 44
                            height: 44
                            iconFile: "rotate-cw.svg"
                            enabled: page.canQuickRotate
                            tip: page.canQuickRotate
                                ? page.tr("devices.rotateNextTip", null, "Pivoter l’écran de +90° (confirmation 20 s)")
                                : page.tr("devices.rotateUnavailable", null, "Rotation rapide indisponible")
                            onClicked: if (page.nextRotationAngle !== null) page.setRotation(page.nextRotationAngle)
                        }
                        QuickActionButton {
                            objectName: "quickResetDrafts"
                            width: 44
                            height: 44
                            iconFile: "reset-drafts.svg"
                            activeHighlight: page.hasPendingDrafts
                            enabled: page.enabled && page.hasPendingDrafts
                            tip: page.hasPendingDrafts
                                ? page.tr("devices.resetDraftsTip", null, "Rétablir les réglages brouillon non appliqués")
                                : page.tr("devices.noDraftsTip", null, "Aucun brouillon en attente")
                            onClicked: page.resetDrafts()
                        }
                    }
                }
            }

            Flickable {
                id: viewport
                objectName: "devicesViewport"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: body.implicitHeight + 16
                acceptedButtons: Qt.NoButton
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    id: scroll
                    objectName: "devicesScrollBar"
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    policy: ScrollBar.AsNeeded
                    visible: canScroll
                    hoverEnabled: true
                    z: 5
                    width: 5
                    implicitWidth: 5
                    padding: 0
                    topPadding: 2
                    bottomPadding: 2
                    minimumSize: 0.14
                    onCanScrollChanged: if (!canScroll) { devicesScrollHideTimer.stop(); scrollingRecent = false }
                    onPositionChanged: if (canScroll) { scrollingRecent = true; devicesScrollHideTimer.restart() }
                    onActiveChanged: if (active && canScroll) { scrollingRecent = true; devicesScrollHideTimer.restart() }
                    Timer {
                        id: devicesScrollHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: scroll.scrollingRecent = false
                    }
                    contentItem: Rectangle {
                        implicitWidth: 5
                        implicitHeight: 24
                        radius: 2.5
                        color: scroll.pressed ? page.colors.accent : page.colors.muted
                        opacity: !scroll.shown ? 0.0 : scroll.pressed ? 0.68 : scroll.hovered ? 0.50 : 0.30
                        Behavior on opacity {
                            NumberAnimation {
                                duration: scroll.shown ? 110 : 240
                                easing.type: scroll.shown ? Easing.OutCubic : Easing.InOutQuad
                            }
                        }
                    }
                    background: Rectangle { implicitWidth: 5; radius: 2.5; color: "transparent" }
                }

                ColumnLayout {
                    id: body
                    x: 10
                    y: 4
                    width: Math.max(0, viewport.width - 30)
                    spacing: 12

                    // SECTION 1: Contextual Deck Mode (parallel multi-Deck inside active profile) & adaptive grid
                    SectionCard {
                        objectName: "sectionDeckMode"
                        visible: page.displaySubTab === "deck"
                        title: page.tr("devices.sectionDeckTitle", null, "Mode Deck & Espace d’affichage")
                        subtitle: (page.activeProfileName ? page.tr("devices.sectionDeckProfilePrefix", { name: page.activeProfileName }, "Profil « " + page.activeProfileName + " » · ") : "")
                                  + page.tr("devices.sectionDeckSubtitle", null, "activation indépendante de cet écran (plusieurs Decks possibles en parallèle)")
                        badgeText: page.selectedDisplayDeckEnabled ? page.tr("devices.deckActiveBadge", null, "Deck actif") : page.tr("devices.inactiveBadge", null, "Inactif")
                        badgeTone: page.selectedDisplayDeckEnabled ? "accent" : "muted"
                        expanded: page.deckSectionOpen
                        onToggleRequested: page.deckSectionOpen = !page.deckSectionOpen

                        // Banner when Deck mode is disabled on this display
                        Rectangle {
                            objectName: "displayDeckDisabledBanner"
                            Layout.fillWidth: true
                            visible: !page.selectedDisplayDeckEnabled
                            implicitHeight: deckDisabledRow.implicitHeight + 16
                            radius: 8
                            color: page.colors.surface
                            border.width: 1
                            border.color: page.colors.border

                            RowLayout {
                                id: deckDisabledRow
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 10
                                Text {
                                    Layout.fillWidth: true
                                    text: page.tr("devices.deckDisabledBanner", null, "Mode Deck désactivé sur cet écran — masqué des Pages et widgets.")
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Studio.StudioButton {
                                    objectName: "enableDisplayDeckBannerBtn"
                                    text: page.tr("devices.enableDeckBtn", null, "Activer le Deck")
                                    highlighted: true
                                    enabled: page.enabled && !!page.selectedScreenRow && page.selectedScreenRow.deck.status === "resolved" && !!page.setDisplayDeckEnabledReal
                                    onClicked: page.toggleDisplayDeckMode(page.requestedOutput, true)
                                }
                            }
                        }

                        // Display mode & feedback for the selected screen (Deck activation switch lives in the left device card)
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: deckSwitchCol.implicitHeight + 20
                            radius: Tokens.compactRadius
                            color: page.colors.surface
                            border.width: 1
                            border.color: page.selectedDisplayDeckEnabled ? page.colors.accent : page.colors.border
                            opacity: page.selectedDisplayDeckEnabled ? 1.0 : 0.65

                            ColumnLayout {
                                id: deckSwitchCol
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    Studio.StudioSwitch {
                                        id: deckFullscreenSwitch
                                        objectName: "deckFullscreenSwitch"
                                        Layout.fillWidth: false
                                        text: page.tr("devices.fullscreenSwitch", null, "Mode plein écran")
                                        font.pixelSize: 13
                                        checked: page.selectedDisplayFullscreen
                                        enabled: page.enabled && !!page.selectedScreenRow && page.selectedScreenRow.deck.status === "resolved"
                                                 && !!page.setDisplayFullscreenReal
                                        onToggled: page.toggleDisplayFullscreen(page.requestedOutput, checked)
                                    }
                                    StatusBadge {
                                        label: page.selectedDisplayFullscreen ? page.tr("devices.fullscreenBadge", null, "Plein écran") : page.tr("devices.windowedBadge", null, "Mode fenêtre")
                                        tone: page.selectedDisplayFullscreen ? "muted" : "accent"
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: page.selectedDisplayFullscreen
                                        ? page.tr("devices.fullscreenNote", null, "Mode plein écran actif. Accès rapide Studio / Fenêtre disponible dans la Vue d’ensemble (▦) ou via Ctrl+Shift+S.")
                                        : (page.selectedIsNonTouch
                                           ? page.tr("devices.windowedNonTouchNote", null, "Mode fenêtre par défaut sur les écrans non-Edge : fenêtre redimensionnable qui laisse Studio accessible. Fermer la fenêtre désactive automatiquement son mode Deck.")
                                           : page.tr("devices.windowedNote", null, "Mode fenêtre actif : ce Deck s’ouvre dans une fenêtre redimensionnable. Fermer la fenêtre désactive automatiquement son mode Deck."))
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    objectName: "deckApplyFeedbackText"
                                    Layout.fillWidth: true
                                    visible: page.deckApplyFeedback.length > 0
                                    text: page.deckApplyFeedback
                                    color: page.colors.accentText
                                    font.pixelSize: 12
                                    font.bold: true
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        // Harmonized Deck display zoom for all displays: 6 presets (75%–200%, 25% steps) + fine 5% slider with Apply
                        ColumnLayout {
                            objectName: "deckZoomControl"
                            visible: !!page.selectedScreenRow
                            Layout.fillWidth: true
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    Layout.fillWidth: true
                                    text: page.tr("devices.zoomHeading", null, "Zoom d’affichage du Deck")
                                    color: page.colors.text
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    objectName: "deckZoomSummary"
                                    text: page.tr("devices.zoomSummary", { current: page.selectedDisplayZoom, draft: page.draftDisplayZoom }, "Actuel : " + page.selectedDisplayZoom + " % · demandé : " + page.draftDisplayZoom + " %")
                                    color: page.hasDisplayZoomDraft ? page.colors.accentText : page.colors.muted
                                    font.pixelSize: 12
                                    textFormat: Text.PlainText
                                }
                                StatusBadge {
                                    objectName: "deckZoomBadge"
                                    label: page.draftDisplayZoom + " % · " + page.selectedDraftGrid.cols + "×" + page.selectedDraftGrid.rows
                                    tone: "accent"
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 6
                                Repeater {
                                    model: Devices.DISPLAY_ZOOM_STEPS
                                    delegate: Studio.StudioButton {
                                        required property int modelData
                                        objectName: "deckZoomBtn_" + modelData
                                        width: 74
                                        height: 44
                                        font.pixelSize: 13
                                        text: modelData + " %"
                                        highlighted: page.selectedDisplayZoom === modelData
                                        enabled: page.enabled && !!page.setDisplayZoomReal && !!page.selectedScreenRow && page.selectedScreenRow.deck.status === "resolved"
                                        onClicked: page.applyDisplayZoom(modelData)
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Studio.StudioSlider {
                                    id: deckZoomSlider
                                    objectName: "deckZoomSlider"
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: 420
                                    Layout.minimumHeight: 44
                                    from: Devices.DISPLAY_ZOOM_MIN
                                    to: Devices.DISPLAY_ZOOM_MAX
                                    stepSize: Devices.DISPLAY_ZOOM_STEP
                                    snapMode: Slider.SnapAlways
                                    value: page.draftDisplayZoom
                                    enabled: page.enabled && !!page.setDisplayZoomReal && !!page.selectedScreenRow && page.selectedScreenRow.deck.status === "resolved"
                                    Accessible.name: page.tr("devices.zoomSliderAccessible", null, "Zoom d’affichage du Deck (75 % à 200 %)")
                                    onMoved: page.draftDisplayZoom = Devices.normalizeDisplayZoom(value, page.selectedIsEdge)
                                }
                                Studio.StudioButton {
                                    objectName: "applyDisplayZoom"
                                    Layout.preferredWidth: 112
                                    Layout.minimumHeight: 44
                                    font.pixelSize: 13
                                    text: page.tr("devices.apply", null, "Appliquer")
                                    highlighted: page.hasDisplayZoomDraft
                                    enabled: page.enabled && !!page.setDisplayZoomReal && !!page.selectedScreenRow
                                             && page.selectedScreenRow.deck.status === "resolved" && page.hasDisplayZoomDraft
                                    onClicked: page.applyDisplayZoom(page.draftDisplayZoom)
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: page.selectedIsEdge
                                    ? page.tr("devices.zoomNoteEdge", null, "Adapte harmonieusement tous les widgets et textes sur le XENEON EDGE (100 % = grille native 64 × 18 recommandée ; réglage fin par pas de 5 % via le curseur).")
                                    : page.tr("devices.zoomNote", null, "Agrandit harmonieusement tous les widgets et textes sur cet écran (150 % recommandé ; 100 % = densité maximale 1:1 ; réglage fin par pas de 5 % via le curseur).")
                                color: page.colors.muted
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                        }

                        // Display layout & adaptive canvas space (scoped to active profile)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.pagesSpaceHeading", { name: page.requestedOutput || page.tr("devices.thisDisplay", null, "cet écran") }, "Pages et espace Deck pour " + (page.requestedOutput || "cet écran"))
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        objectName: "selectedDisplayContentSummary"
                                        Layout.fillWidth: true
                                        text: (page.selectedDisplayCfg.configured
                                               ? page.tr("devices.cardConfigured", { pages: page.selectedDisplayCfg.pageCount, widgets: page.selectedDisplayCfg.widgetCount }, page.selectedDisplayCfg.pageCount + " page(s) · " + page.selectedDisplayCfg.widgetCount + " widget(s)")
                                               : (page.requestedOutput === page.activeDeckOutput ? page.tr("devices.usesPrimaryProfile", null, "Utilise la configuration principale du profil") : page.tr("devices.noPagesByDefault", null, "Aucune page ni widget par défaut")))
                                              + page.tr("devices.adaptedGridSuffix", { cols: page.selectedRecommendedGrid.cols, rows: page.selectedRecommendedGrid.rows, w: page.selectedRecommendedGrid.cols * 20, h: page.selectedRecommendedGrid.rows * 20 }, " · grille adaptée " + page.selectedRecommendedGrid.cols + " × " + page.selectedRecommendedGrid.rows + " (" + (page.selectedRecommendedGrid.cols * 20) + " × " + (page.selectedRecommendedGrid.rows * 20) + " px logiques)")
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        visible: page.selectedNeedsManualGridFit
                                        text: page.tr("devices.savedGridDiffers", { cols: page.selectedConfiguredCols, rows: page.selectedConfiguredRows, widgets: page.selectedDisplayCfg.widgetCount }, "Grille enregistrée : " + page.selectedConfiguredCols + " × " + page.selectedConfiguredRows + " (différente de la résolution détectée · " + page.selectedDisplayCfg.widgetCount + " widget(s) à recadrer).")
                                        color: page.colors.accentText
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                    }
                                }
                                Studio.StudioButton {
                                    objectName: "fitGridToScreenButton"
                                    visible: !!page.setDisplayGridReal && !!page.selectedScreenRow && page.selectedNeedsManualGridFit
                                    Layout.minimumHeight: 44
                                    font.pixelSize: 12
                                    text: page.tr("devices.fitGridButton", null, "Ajuster la grille")
                                    highlighted: true
                                    enabled: page.enabled && page.selectedNeedsManualGridFit
                                    onClicked: page.fitDisplayGridToSelected()
                                }
                            }
                        }
                    }

                    // SECTION 2: Real Display settings (compositor — contextual to verified XENEON EDGE)
                    SectionCard {
                        objectName: "sectionDisplay"
                        visible: page.selectedIsEdge && page.displaySubTab === "display"
                        title: page.tr("devices.sectionDisplayTitle", null, "Affichage réel")
                        subtitle: page.display ? page.tr("devices.sectionDisplaySubtitleBackend", { backend: page.display.backend || page.tr("devices.probeCompositor", null, "Compositeur") }, (page.display.backend || "Compositeur") + " · modes vidéo, échelle et orientation") : page.tr("devices.sectionDisplaySubtitle", null, "Modes vidéo, échelle et orientation")
                        badgeText: page.realAvailable ? page.tr("devices.realBadge", null, "Réel · 20 s") : page.tr("devices.readOnlyBadge", null, "Lecture seule")
                        badgeTone: page.realAvailable ? "accent" : "muted"
                        expanded: page.displaySectionOpen
                        onToggleRequested: page.displaySectionOpen = !page.displaySectionOpen

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            // Subsection: Video mode & VRR
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.videoModeHeading", null, "Mode vidéo")
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        text: page.modes.length ? page.tr("devices.modesCount", { count: page.modes.length }, page.modes.length + " mode(s)") : ""
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        visible: page.modes.length > 0
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: !page.modes.length
                                    text: page.probeResult
                                        ? page.tr("devices.noModesAvailable", null, "Aucun mode vidéo détaillé disponible pour cette session.")
                                        : page.tr("devices.modesNeedScan", null, "Modes vidéo et échelle : lancer le scan détaillé.")
                                    color: page.colors.muted
                                    font.pixelSize: 13
                                    wrapMode: Text.Wrap
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: page.modes.length > 0
                                    spacing: 8

                                    Studio.StudioComboBox {
                                        id: modeCombo
                                        objectName: "displayModeCombo"
                                        Layout.fillWidth: true
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        popupZoom: page.studioZoom
                                        Accessible.name: page.tr("devices.videoModeAccessible", null, "Mode vidéo de l’écran")
                                        model: page.modeOptions
                                        textRole: "label"
                                        valueRole: "value"
                                        enabled: page.enabled && page.modes.length > 0
                                        currentIndex: {
                                            const idx = page.modeOptions.findIndex(o => o.value === page.draftModeId)
                                            if (idx >= 0) return idx
                                            const cur = page.display ? page.modeOptions.findIndex(o => o.value === page.display.currentMode) : -1
                                            return Math.max(0, cur)
                                        }
                                        onActivated: idx => {
                                            if (idx >= 0 && idx < page.modeOptions.length)
                                                page.draftModeId = page.modeOptions[idx].value
                                        }
                                    }

                                    Studio.StudioButton {
                                        objectName: "applyDisplayMode"
                                        Layout.preferredWidth: 112
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        text: page.tr("devices.apply", null, "Appliquer")
                                        highlighted: !!page.display && page.draftModeId !== "" && page.draftModeId !== page.display.currentMode
                                        enabled: !!page.display && page.draftModeId !== "" && page.draftModeId !== page.display.currentMode
                                                 && page.canWrite("mode", page.draftModeId, "")
                                        onClicked: page.setMode(page.draftModeId)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: !!page.display && page.display.vrrSupported === true
                                    spacing: 10
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.vrrHeading", null, "Fréquence variable (VRR)")
                                        color: page.colors.text
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    Studio.StudioButton {
                                        objectName: "toggleVrrButton"
                                        Layout.minimumHeight: 44
                                        Layout.preferredWidth: 156
                                        font.pixelSize: 13
                                        text: page.display && page.display.vrrEnabled ? page.tr("devices.vrrOn", null, "VRR : activé") : page.tr("devices.vrrOff", null, "VRR : désactivé")
                                        highlighted: !!page.display && page.display.vrrEnabled === true
                                        enabled: !!page.display && page.canWrite("vrr", !page.display.vrrEnabled, "")
                                        onClicked: page.write("vrr", !page.display.vrrEnabled, "")
                                    }
                                }
                            }

                            SectionRule { visible: !!page.display && page.display.scale != null }

                            // Subsection: Scale
                            ColumnLayout {
                                Layout.fillWidth: true
                                visible: !!page.display && page.display.scale != null
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.scaleHeading", null, "Échelle")
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        text: page.tr("devices.scaleSummary", { current: page.display && page.display.scale != null ? page.display.scale.toFixed(2) : "—", draft: page.draftScale.toFixed(2) }, "Actuelle : " + (page.display && page.display.scale != null ? page.display.scale.toFixed(2) : "—") + "× · demandée : " + page.draftScale.toFixed(2) + "×")
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Studio.StudioSlider {
                                        Layout.fillWidth: true
                                        Layout.minimumHeight: 44
                                        enabled: visible && page.canWrite("scale", page.draftScale, "")
                                        from: 0.5
                                        to: 4
                                        stepSize: 0.05
                                        value: page.draftScale
                                        onMoved: page.draftScale = value
                                    }
                                    Studio.StudioButton {
                                        objectName: "applyDisplayScale"
                                        Layout.preferredWidth: 112
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        text: page.tr("devices.apply", null, "Appliquer")
                                        highlighted: !!page.display && page.display.scale != null && Math.abs(page.draftScale - page.display.scale) > 0.001
                                        enabled: !!page.display && page.display.scale != null
                                                 && page.canWrite("scale", page.draftScale, "") && page.draftScale !== page.display.scale
                                        onClicked: page.setScale(page.draftScale)
                                    }
                                }
                            }

                            SectionRule {}

                            // Subsection: Orientation + compact geometric preview
                            GridLayout {
                                Layout.fillWidth: true
                                columns: width >= 480 ? 2 : 1
                                columnSpacing: 14
                                rowSpacing: 10

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignTop
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.orientationHeading", null, "Orientation")
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Repeater {
                                            model: [0, 90, -90, 180, -180]
                                            delegate: Studio.StudioButton {
                                                required property int modelData
                                                objectName: "rotate_" + modelData
                                                width: Math.max(66, implicitWidth)
                                                height: 44
                                                font.pixelSize: 13
                                                text: (modelData > 0 ? "+" : "") + modelData + "°"
                                                highlighted: page.rotationDegrees !== null && page.rotationDegrees === ((modelData + 360) % 360)
                                                enabled: page.canWrite("rotation", modelData, "")
                                                onClicked: page.setRotation(modelData)
                                            }
                                        }
                                    }
                                    Text {
                                        objectName: "rotationDimensions"
                                        Layout.fillWidth: true
                                        text: page.rotationGeometry
                                            ? page.tr("devices.realFormat", { w: page.rotationGeometry.width, h: page.rotationGeometry.height }, "Format réel : " + page.rotationGeometry.width + " × " + page.rotationGeometry.height)
                                            : page.tr("devices.orientationUnverified", null, "Orientation réelle non vérifiée.")
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 196
                                    Layout.preferredHeight: 96
                                    Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
                                    visible: !!page.rotationGeometry
                                    radius: Tokens.compactRadius
                                    color: page.colors.surface
                                    border.width: 1
                                    border.color: page.colors.border

                                    Rectangle {
                                        readonly property real previewScale: page.rotationGeometry
                                            ? Math.min(Math.max(0, parent.width - 20) / page.rotationGeometry.width,
                                                       Math.max(0, parent.height - 20) / page.rotationGeometry.height) : 0
                                        anchors.centerIn: parent
                                        width: page.rotationGeometry ? page.rotationGeometry.width * previewScale : 0
                                        height: page.rotationGeometry ? page.rotationGeometry.height * previewScale : 0
                                        radius: 4
                                        color: page.colors.panel
                                        border.width: 1
                                        border.color: page.colors.focus
                                        Text {
                                            anchors.centerIn: parent
                                            text: "↑"
                                            rotation: page.rotationDegrees === null ? 0 : -page.rotationDegrees
                                            color: page.colors.accentText
                                            font.pixelSize: 18
                                            font.bold: true
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // SECTION 3: Hardware settings (DDC/CI — contextual to verified XENEON EDGE)
                    SectionCard {
                        objectName: "sectionHardware"
                        visible: page.selectedIsEdge && page.displaySubTab === "hardware"
                        title: page.tr("devices.sectionHardwareTitle", null, "Réglages matériels réels (DDC/CI)")
                        subtitle: page.ddc
                            ? page.tr("devices.ddcSummary", {
                                caps: Devices.sourceLabel(page.ddc.capabilityStatus, page.i18n),
                                vals: Devices.sourceLabel(page.ddc.valueStatus, page.i18n),
                                read: page.ddc.features.filter(f => f.kind).length,
                                declared: page.ddc.features.filter(f => f.declared).length
                            }, "Capacités : " + Devices.sourceLabel(page.ddc.capabilityStatus, page.i18n)
                              + " · valeurs : " + Devices.sourceLabel(page.ddc.valueStatus, page.i18n)
                              + " · " + page.ddc.features.filter(f => f.kind).length + " lue(s) / "
                              + page.ddc.features.filter(f => f.declared).length + " annoncée(s)")
                            : page.probeResult
                              ? page.tr("devices.ddcNone", null, "Aucun réglage DDC/CI confirmé pour cet écran.")
                              : page.tr("devices.ddcNeedScan", null, "Lancer le scan détaillé pour lire les réglages de l’écran.")
                        badgeText: page.ddc ? page.tr("devices.ddcBadge", null, "DDC/CI · 20 s") : page.tr("devices.unreadBadge", null, "Non lu")
                        badgeTone: page.ddc ? "accent" : "muted"
                        expanded: page.hardwareSectionOpen
                        onToggleRequested: page.hardwareSectionOpen = !page.hardwareSectionOpen

                        RowLayout {
                            Layout.fillWidth: true
                            visible: !page.ddcFeaturesVisible.length
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: page.probeResult
                                    ? page.tr("devices.vcpNone", null, "Aucun code VCP actif ou annoncé sur cet écran.")
                                    : page.tr("devices.vcpRunScan", null, "Lance un scan avec le bouton dédié en haut de la colonne de gauche.")
                                color: page.colors.muted
                                font.pixelSize: 13
                                wrapMode: Text.Wrap
                            }
                            Studio.StudioButton {
                                objectName: "readDdcButton"
                                visible: page.scanAvailable && !page.probeBusy
                                text: page.tr("devices.readDdcButton", null, "Lire DDC/CI")
                                highlighted: true
                                onClicked: page.requestScan()
                            }
                        }

                        Repeater {
                            model: page.ddcFeaturesVisible
                            delegate: ColumnLayout {
                                id: featureRow
                                required property var modelData
                                required property int index
                                property real draft: modelData.kind === "continuous" ? modelData.current : 0
                                property string choiceDraft: modelData.kind === "choice" && typeof modelData.current === "string" ? modelData.current : ""
                                readonly property var choiceOptions: {
                                    void page.activeLocale
                                    return Devices.choiceFeatureOptions(modelData, page.i18n)
                                }
                                readonly property string localizedLabel: {
                                    void page.activeLocale
                                    return Devices.featureLabel(modelData, page.i18n)
                                }
                                readonly property bool isReadOnlyInput: modelData.code === "60"
                                readonly property bool isDirty: modelData.kind === "continuous"
                                    ? Math.round(draft) !== modelData.current
                                    : (modelData.kind === "choice" && choiceDraft !== "" && choiceDraft !== modelData.current)
                                onIsDirtyChanged: page.setDdcDraftDirty(modelData.code, isDirty)
                                Component.onDestruction: page.setDdcDraftDirty(modelData.code, false)
                                Connections {
                                    target: page
                                    function onDraftResetRevisionChanged() {
                                        featureRow.draft = featureRow.modelData.kind === "continuous" ? featureRow.modelData.current : 0
                                        featureRow.choiceDraft = featureRow.modelData.kind === "choice" && typeof featureRow.modelData.current === "string" ? featureRow.modelData.current : ""
                                    }
                                }
                                Layout.fillWidth: true
                                spacing: 6

                                SectionRule { visible: featureRow.index > 0 }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        Layout.fillWidth: true
                                        text: featureRow.localizedLabel + " (0x" + featureRow.modelData.code + ")"
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    StatusBadge {
                                        visible: featureRow.isReadOnlyInput
                                        label: page.tr("devices.readOnlyBadge", null, "Lecture seule")
                                        tone: "muted"
                                    }
                                    Text {
                                        text: featureRow.modelData.kind
                                            ? page.tr("devices.vcpRealValue", { value: Devices.valueLabel(featureRow.modelData.current, page.i18n) }, "Réel : " + Devices.valueLabel(featureRow.modelData.current, page.i18n))
                                              + (featureRow.modelData.kind === "continuous" ? " / " + featureRow.modelData.maximum : "")
                                            : page.tr("devices.vcpDeclared", null, "Annoncé")
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        textFormat: Text.PlainText
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: featureRow.isReadOnlyInput
                                             || !featureRow.modelData.kind
                                             || (featureRow.modelData.kind === "choice" && !featureRow.modelData.choices.length)
                                    text: featureRow.isReadOnlyInput
                                        ? page.tr("devices.vcpInputReadOnly", null, "Lecture seule : changement d’entrée vidéo non réversible.")
                                        : !featureRow.modelData.kind
                                          ? page.tr("devices.vcpUnconfirmed", null, "Valeur non confirmée") + (featureRow.modelData.choices.length ? page.tr("devices.vcpOptionsSuffix", { options: featureRow.modelData.choices.join(", ") }, " · options : " + featureRow.modelData.choices.join(", ")) : "")
                                          : page.tr("devices.vcpNoOptions", null, "Options non transmises par l’écran.")
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: featureRow.modelData.kind === "continuous"
                                    spacing: 8
                                    Studio.StudioSlider {
                                        Layout.fillWidth: true
                                        Layout.minimumHeight: 44
                                        enabled: visible && page.canWrite("vcp", Math.round(featureRow.draft), featureRow.modelData.code)
                                        from: 0
                                        to: visible ? featureRow.modelData.maximum : 1
                                        stepSize: 1
                                        value: visible ? featureRow.draft : 0
                                        onMoved: featureRow.draft = Math.round(value)
                                    }
                                    Text {
                                        Layout.preferredWidth: 38
                                        horizontalAlignment: Text.AlignRight
                                        text: String(Math.round(featureRow.draft))
                                        color: featureRow.isDirty ? page.colors.accentText : page.colors.text
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    Studio.StudioButton {
                                        Layout.preferredWidth: 112
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        text: page.tr("devices.apply", null, "Appliquer")
                                        highlighted: featureRow.isDirty
                                        enabled: page.canWrite("vcp", Math.round(featureRow.draft), featureRow.modelData.code)
                                                 && Math.round(featureRow.draft) !== featureRow.modelData.current
                                        onClicked: page.setFeature(featureRow.modelData.code, Math.round(featureRow.draft))
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: featureRow.modelData.kind === "choice" && featureRow.choiceOptions.length > 0 && !featureRow.isReadOnlyInput
                                    spacing: 8
                                    Studio.StudioComboBox {
                                        objectName: "vcpChoiceCombo_" + featureRow.modelData.code
                                        Layout.fillWidth: true
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        popupZoom: page.studioZoom
                                        Accessible.name: featureRow.localizedLabel
                                        model: featureRow.choiceOptions
                                        textRole: "label"
                                        valueRole: "value"
                                        enabled: page.enabled && featureRow.choiceOptions.length > 0
                                        currentIndex: {
                                            const idx = featureRow.choiceOptions.findIndex(o => o.value === featureRow.choiceDraft)
                                            if (idx >= 0) return idx
                                            const cur = featureRow.choiceOptions.findIndex(o => o.value === page.featureValue(featureRow.modelData))
                                            return Math.max(0, cur)
                                        }
                                        onActivated: idx => {
                                            if (idx >= 0 && idx < featureRow.choiceOptions.length)
                                                featureRow.choiceDraft = featureRow.choiceOptions[idx].value
                                        }
                                    }
                                    Studio.StudioButton {
                                        Layout.preferredWidth: 112
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        text: page.tr("devices.apply", null, "Appliquer")
                                        highlighted: featureRow.isDirty
                                        enabled: featureRow.choiceDraft !== ""
                                                 && featureRow.choiceDraft !== page.featureValue(featureRow.modelData)
                                                 && page.canWrite("vcp", featureRow.choiceDraft, featureRow.modelData.code)
                                        onClicked: page.setFeature(featureRow.modelData.code, featureRow.choiceDraft)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: page.ddcFeaturesUnconfirmed.length > 0
                            text: {
                                void page.activeLocale
                                const labels = page.ddcFeaturesUnconfirmed.map(f => Devices.featureLabel(f, page.i18n)).join(", ")
                                return page.tr("devices.vcpUnconfirmedList", { items: labels }, "Non confirmés : " + labels)
                            }
                            color: page.colors.muted
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }
                    }

                    // SECTION 4: Contextual technical specifications (EDID/DDC for Edge, Qt metadata for any other display)
                    SectionCard {
                        objectName: "sectionSpecs"
                        visible: page.displaySubTab === "specs"
                        title: page.tr("devices.sectionSpecsTitle", null, "Fiche technique")
                        subtitle: page.selectedIsEdge
                            ? page.tr("devices.specsEdgeSubtitle", null, "Identification matérielle (EDID / DDC) et caractéristiques d’affichage")
                            : page.tr("devices.specsOtherSubtitle", { name: page.requestedOutput || page.tr("devices.thisOutput", null, "cet affichage") }, "Métadonnées détectées pour " + (page.requestedOutput || "cet affichage"))
                        badgeText: page.tr("devices.readOnlyBadge", null, "Lecture seule")
                        badgeTone: "muted"
                        expanded: page.specsSectionOpen
                        onToggleRequested: page.specsSectionOpen = !page.specsSectionOpen

                        GridLayout {
                            objectName: "informationGrid"
                            Layout.fillWidth: true
                            columns: width >= 460 ? 2 : 1
                            columnSpacing: 12
                            rowSpacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignTop
                                implicitHeight: identity.implicitHeight + 24
                                radius: Tokens.compactRadius
                                color: page.colors.surface
                                border.width: 1
                                border.color: page.colors.border

                                ColumnLayout {
                                    id: identity
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.identityHeading", null, "Identification")
                                        color: page.colors.accentText
                                        font.pixelSize: 14
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                    }
                                    Repeater {
                                        model: page.contextualInfo.identity
                                        delegate: GridLayout {
                                            id: identityRow
                                            required property var modelData
                                            Layout.fillWidth: true
                                            columns: width >= 240 ? 2 : 1
                                            columnSpacing: 10
                                            rowSpacing: 2
                                            Text {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 110
                                                Layout.alignment: Qt.AlignTop
                                                text: identityRow.modelData.label
                                                color: page.colors.muted
                                                font.pixelSize: 12
                                                wrapMode: Text.Wrap
                                                textFormat: Text.PlainText
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                objectName: "value_" + identityRow.modelData.label
                                                Layout.preferredWidth: 135
                                                text: identityRow.modelData.value
                                                color: page.colors.text
                                                font.pixelSize: 13
                                                font.bold: true
                                                wrapMode: Text.Wrap
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        visible: !page.contextualInfo.identity.length
                                        text: page.probeResult
                                            ? page.tr("devices.noExtraIdentity", null, "Aucune information d’identification supplémentaire reçue.")
                                            : page.tr("devices.identityNeedScan", null, "Fabricant et série : scan détaillé requis.")
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignTop
                                implicitHeight: characteristics.implicitHeight + 24
                                radius: Tokens.compactRadius
                                color: page.colors.surface
                                border.width: 1
                                border.color: page.colors.border

                                ColumnLayout {
                                    id: characteristics
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8
                                    Text {
                                        Layout.fillWidth: true
                                        text: page.tr("devices.characteristicsHeading", null, "Caractéristiques")
                                        color: page.colors.accentText
                                        font.pixelSize: 14
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                    }
                                    Repeater {
                                        model: page.contextualInfo.characteristics
                                        delegate: GridLayout {
                                            id: characteristicsRow
                                            required property var modelData
                                            Layout.fillWidth: true
                                            columns: width >= 240 ? 2 : 1
                                            columnSpacing: 10
                                            rowSpacing: 2
                                            Text {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 110
                                                Layout.alignment: Qt.AlignTop
                                                text: characteristicsRow.modelData.label
                                                color: page.colors.muted
                                                font.pixelSize: 12
                                                wrapMode: Text.Wrap
                                                textFormat: Text.PlainText
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                objectName: "value_" + characteristicsRow.modelData.label
                                                Layout.preferredWidth: 135
                                                text: characteristicsRow.modelData.value
                                                color: page.colors.text
                                                font.pixelSize: 13
                                                font.bold: true
                                                wrapMode: Text.Wrap
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        visible: !page.contextualInfo.characteristics.length
                                        text: page.tr("devices.noDataYet", null, "Aucune donnée disponible pour le moment.")
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: page.selectedIsEdge && !!page.probeResult && !!page.edge.target && page.information.missing.length > 0
                            text: page.tr("devices.notReported", { items: page.information.missing.join(", ") }, "Non transmis : " + page.information.missing.join(", ") + ".")
                            color: page.colors.muted
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }

                        SectionRule {}

                        // Compact multi-Deck diagnostic summary
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: page.tr("devices.multiDeckSummary", {
                                    decks: page.activeDeckCount,
                                    targets: page.checks.distinctTargets,
                                    studio: page.checks.studioResolved ? page.tr("devices.yes", null, "oui") : page.tr("devices.no", null, "non")
                                }, "Multi-Deck : " + page.activeDeckCount + " Deck(s) actif(s) · "
                                      + page.checks.distinctTargets + " sortie(s) hors Studio · Studio distinct : "
                                      + (page.checks.studioResolved ? "oui" : "non"))
                                color: page.colors.muted
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                            StatusBadge {
                                label: page.checks.ready ? page.tr("devices.multiReady", null, "Multi-écrans prêt") : page.tr("devices.incomplete", null, "Incomplet")
                                tone: page.checks.ready ? "accent" : "muted"
                            }
                        }
                    }
                }
            }
        }
    }

    Design.EdgeSurface {
        id: confirmation
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: page.writeState === "confirm" || ["restoring","confirming","applied","rolled_back","rollback_failed","refused","error","unchanged"].includes(page.writeState)
        height: footer.implicitHeight + 24
        color: page.colors.panel
        border.color: page.colors.focus
        border.width: page.writeState === "confirm" ? 2 : 1
        radius: Tokens.cardRadius
        ColumnLayout {
            id: footer
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
            Text {
                Layout.fillWidth: true
                color: page.colors.text
                font.pixelSize: 14
                font.bold: true
                wrapMode: Text.Wrap
                text: ({
                    confirm: page.tr("devices.confirmPrompt", null, "Réglage réel vérifié. Confirmer sous 20 s ou retour automatique."),
                    restoring: page.tr("devices.probeRestoring", null, "Restauration en cours…"),
                    confirming: page.tr("devices.probeConfirming", null, "Confirmation en cours…"),
                    applied: page.tr("devices.confirmApplied", null, "Réglage confirmé."),
                    rolled_back: page.tr("devices.confirmRolledBack", null, "Réglage précédent restauré."),
                    rollback_failed: page.tr("devices.confirmRollbackFailed", null, "Retour non vérifié : contrôler l’écran et les réglages système."),
                    refused: page.tr("devices.confirmRefused", null, "Commande refusée : identité ou capacité non confirmée."),
                    error: page.tr("devices.confirmError", null, "Opération interrompue : vérifier l’état réel."),
                    unchanged: page.tr("devices.confirmUnchanged", null, "Valeur déjà appliquée.")
                })[page.writeState] || ""
            }
            RowLayout {
                Layout.fillWidth: true
                visible: page.writeState === "confirm"
                spacing: 8
                Studio.StudioButton {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 44
                    font.pixelSize: 14
                    text: page.tr("devices.keepButton", null, "Conserver")
                    highlighted: true
                    onClicked: if (page.decideReal) page.decideReal(true)
                }
                Studio.StudioButton {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 44
                    font.pixelSize: 14
                    text: page.tr("devices.cancelButton", null, "Annuler")
                    onClicked: if (page.decideReal) page.decideReal(false)
                }
            }
        }
    }
}

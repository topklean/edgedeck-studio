import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../../core/DeckTarget.js" as Targets
import "../../design" as Design
import "../../design/Tokens.js" as Tokens
import "../../studio" as Studio
import "Devices.js" as Devices

Item {
    id: page
    required property var studioContext
    required property var screens
    required property string configuredOutput
    required property string configuredStudio
    property string activeDeckOutput: configuredOutput
    property string requestedOutput: activeDeckOutput
    property var applyDeckOutputReal: null
    property string deckApplyFeedback: ""
    readonly property var colors: studioContext.colors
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
    property string activeSection: "all"
    property bool displaySectionOpen: true
    property bool hardwareSectionOpen: true
    property bool specsSectionOpen: true
    property bool diagnosticSectionOpen: true
    readonly property bool allSectionsOpen: displaySectionOpen && hardwareSectionOpen && specsSectionOpen && diagnosticSectionOpen
    readonly property var information: Devices.informationRows(edge.target, display, edid, ddc)
    readonly property var selectedMode: Devices.modeById(modes, display && display.currentMode)
    readonly property var preferredModeObj: Devices.preferredMode(modes)
    readonly property var modeOptions: Devices.modeChoices(modes, display && display.currentMode)
    readonly property var rotationDegrees: Devices.orientation(display && display.transform)
    readonly property var nextRotationAngle: Devices.nextRotation(rotationDegrees)
    readonly property var rotationGeometry: rotationDegrees === null ? null : Devices.rotationGeometry(
        selectedMode && edge.target ? {capabilities:{width:selectedMode.width,height:selectedMode.height}} : edge.target, rotationDegrees === 270 ? -90 : rotationDegrees)
    readonly property bool canApplyPreferredMode: !!preferredModeObj && !!display && preferredModeObj.id !== display.currentMode && canWrite("mode", preferredModeObj.id, "")
    readonly property bool canQuickRotate: nextRotationAngle !== null && canWrite("rotation", nextRotationAngle, "")
    readonly property bool hasPendingDrafts: (!!display && display.scale != null && Math.abs(draftScale - display.scale) > 0.001)
        || (!!display && !!display.currentMode && draftModeId !== "" && draftModeId !== display.currentMode)
        || Object.keys(ddcDraftDirtyMap).some(k => ddcDraftDirtyMap[k] === true)
    readonly property var sectionsModel: [
        {key: "all", label: "Toutes les sections"},
        {key: "diagnostic", label: "Cible du Deck & Sorties"},
        {key: "display", label: "Affichage"},
        {key: "hardware", label: "Matériel (DDC/CI)"},
        {key: "specs", label: "Fiche technique"}
    ]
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
        ddcDraftDirtyMap = ({})
        draftResetRevision = draftResetRevision === 2147483647 ? 0 : draftResetRevision + 1
        return true
    }
    function toggleAllSections() {
        const next = !allSectionsOpen
        displaySectionOpen = next
        hardwareSectionOpen = next
        specsSectionOpen = next
        diagnosticSectionOpen = next
    }
    function selectSection(key) {
        activeSection = key
        if (key === "display") displaySectionOpen = true
        else if (key === "hardware") hardwareSectionOpen = true
        else if (key === "specs") specsSectionOpen = true
        else if (key === "diagnostic") diagnosticSectionOpen = true
        viewport.contentY = 0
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
    readonly property var currentDeck: Targets.resolveDeck("primary", configuredOutput, screens)
    readonly property var activeDeck: Targets.resolveDeck("primary", activeDeckOutput, screens)
    readonly property var candidate: Targets.resolveDeck("primary", requestedOutput, screens)
    readonly property var predictedStudio: Devices.studioName(requestedOutput, configuredStudio, screens)
    readonly property var checks: Devices.prerequisites(inventory.rows, predictedStudio, candidate)
    readonly property var deckTargetOptions: Devices.deckTargetChoices(inventory.rows, activeDeckOutput, configuredOutput, predictedStudio)
    readonly property var nonTouchTargets: Devices.nonTouchRows(inventory.rows)
    readonly property var activeDeckRow: inventory.rows.find(r => r.name === activeDeckOutput) || null
    readonly property var selectedScreenRow: inventory.rows.find(r => r.name === requestedOutput) || null
    readonly property bool activeDeckIsNonTouch: !!activeDeckRow && Devices.isNonTouchRow(activeDeckRow)
    readonly property bool selectedIsNonTouch: !!selectedScreenRow && Devices.isNonTouchRow(selectedScreenRow)
    readonly property bool canApplyDeckTarget: enabled && !!applyDeckOutputReal && !!candidate && candidate.status === "resolved" && requestedOutput !== activeDeckOutput
    enabled: studioContext.active && studioContext.windowVisible
    onActiveDeckOutputChanged: {
        if (activeDeckOutput) requestedOutput = activeDeckOutput
    }
    function applyDeckTarget(name) {
        if (!enabled || !applyDeckOutputReal) return false
        const targetName = typeof name === "string" ? name.trim() : ""
        if (!targetName) return false
        const deck = Targets.resolveDeck("primary", targetName, screens)
        if (!deck || deck.status !== "resolved") {
            deckApplyFeedback = "Impossible d’appliquer " + targetName + " : sortie absente ou ambiguë."
            return false
        }
        const ok = !!applyDeckOutputReal(targetName)
        if (ok) {
            requestedOutput = targetName
            const row = inventory.rows.find(r => r.name === targetName)
            const nonTouch = row && Devices.isNonTouchRow(row)
            deckApplyFeedback = "Cible du Deck déplacée sur " + targetName
                + (nonTouch ? " (écran non tactile · pilotable à la souris)." : ".")
        } else {
            deckApplyFeedback = "Échec du changement de cible vers " + targetName + "."
        }
        return ok
    }
    function resetDeckTarget() {
        if (!enabled) return false
        requestedOutput = configuredOutput
        if (applyDeckOutputReal) {
            const ok = !!applyDeckOutputReal("")
            deckApplyFeedback = ok
                ? "Cible du Deck rétablie sur la configuration de lancement (" + configuredOutput + ")."
                : "Impossible de rétablir la configuration de lancement."
            return ok
        }
        deckApplyFeedback = ""
        return true
    }

    function choose(name) {
        if (!enabled) return false
        const deck = Targets.resolveDeck("primary", name, screens)
        if (!deck || deck.status !== "resolved") return false
        requestedOutput = name
        return true
    }
    function resetChoice() {
        if (enabled) requestedOutput = configuredOutput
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
                Accessible.name: card.title + (card.expanded ? " — replier" : " — déplier")
                onClicked: card.toggleRequested()
                background: Rectangle {
                    radius: Tokens.cardRadius
                    color: cardHeader.down ? page.colors.pressed : cardHeader.hovered ? page.colors.hover : "transparent"
                    Rectangle {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 5 }
                        width: 3
                        height: Math.max(12, parent.height - 16)
                        radius: 1.5
                        color: page.colors.accent
                        opacity: card.expanded ? 1.0 : 0.25
                    }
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

        // Column 1: Quick actions bar + detected device summary + section navigation
        Rectangle {
            id: leftRail
            objectName: "devicesLeftRail"
            Layout.preferredWidth: 256
            Layout.minimumWidth: 224
            Layout.maximumWidth: 280
            Layout.fillHeight: true
            radius: Tokens.cardRadius
            color: page.colors.panel
            border.width: 1
            border.color: page.colors.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: "ACTIONS RAPIDES"
                    color: page.colors.muted
                    font.pixelSize: 11
                    font.bold: true
                    Layout.leftMargin: 2
                }

                RowLayout {
                    id: quickActionsBar
                    objectName: "devicesQuickActionsBar"
                    Layout.fillWidth: true
                    spacing: 4

                    QuickActionButton {
                        objectName: "scanDevices"
                        iconFile: "scan.svg"
                        highlighted: page.scanAvailable && !page.probeBusy && !page.probeResult
                        enabled: page.scanAvailable && !page.probeBusy
                        tip: page.probeBusy ? "Opération en cours…"
                            : page.probeResult ? "Relancer le scan détaillé"
                            : "Scanner les écrans"
                        onClicked: page.requestScan()
                    }
                    QuickActionButton {
                        objectName: "quickPreferredMode"
                        iconFile: "preferred-mode.svg"
                        enabled: page.canApplyPreferredMode
                        tip: page.preferredModeObj
                            ? "Appliquer le mode préféré (" + Devices.modeLabel(page.preferredModeObj) + ") · confirmation 20 s"
                            : "Mode natif préféré indisponible"
                        onClicked: if (page.preferredModeObj) page.setMode(page.preferredModeObj.id)
                    }
                    QuickActionButton {
                        objectName: "quickRotateNext"
                        iconFile: "rotate-cw.svg"
                        enabled: page.canQuickRotate
                        tip: page.canQuickRotate
                            ? "Pivoter l’écran de +90° (confirmation 20 s)"
                            : "Rotation rapide indisponible"
                        onClicked: if (page.nextRotationAngle !== null) page.setRotation(page.nextRotationAngle)
                    }
                    QuickActionButton {
                        objectName: "quickResetDrafts"
                        iconFile: "reset-drafts.svg"
                        activeHighlight: page.hasPendingDrafts
                        enabled: page.enabled && page.hasPendingDrafts
                        tip: page.hasPendingDrafts
                            ? "Rétablir les réglages brouillon non appliqués"
                            : "Aucun brouillon en attente"
                        onClicked: page.resetDrafts()
                    }
                    QuickActionButton {
                        objectName: "quickToggleFold"
                        iconFile: page.allSectionsOpen ? "collapse-all.svg" : "expand-all.svg"
                        enabled: page.enabled
                        tip: page.allSectionsOpen ? "Tout replier" : "Tout déplier"
                        onClicked: page.toggleAllSections()
                    }
                }

                SectionRule {}

                // Compact active Deck target & detected device card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: deviceSummaryCol.implicitHeight + 16
                    radius: Tokens.compactRadius
                    color: page.colors.surface
                    border.width: 1
                    border.color: (page.activeDeck && page.activeDeck.status === "resolved") || page.edge.status === "resolved" ? page.colors.accent : page.colors.border

                    ColumnLayout {
                        id: deviceSummaryCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: "CIBLE DU DECK"
                                color: page.colors.muted
                                font.pixelSize: 10
                                font.bold: true
                            }
                            StatusBadge {
                                visible: !!page.activeDeckRow
                                label: page.activeDeckIsNonTouch ? "Non tactile" : "Edge"
                                tone: page.activeDeckIsNonTouch ? "muted" : "accent"
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: page.activeDeckRow
                                ? (page.activeDeckRow.name + (page.activeDeckRow.details && page.activeDeckRow.details.model ? " · " + page.activeDeckRow.details.model : ""))
                                : (page.edge.target ? page.edge.target.details.model : page.activeDeckOutput)
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.bold: true
                            color: page.colors.text
                            elide: Text.ElideRight
                        }
                        Text {
                            objectName: "edgeStatus"
                            Layout.fillWidth: true
                            text: Devices.scanStatus(page.scanStats, page.edge)
                            color: page.edge.status === "resolved" ? page.colors.accentText : page.colors.muted
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: page.nonTouchTargets.length > 0
                            text: page.nonTouchTargets.length + " autre(s) écran(s) non tactile(s) sélectionnable(s)"
                            color: page.colors.accentText
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 4
                            visible: !!page.probeResult
                            StatusBadge {
                                label: (page.probeResult ? (page.probeResult.displayBackend || "Comp.") : "Comp.")
                                       + " : " + Devices.sourceLabel(page.probeResult ? (page.probeResult.sources.display || page.probeResult.sources.niri) : "")
                                tone: Devices.sourceTone(page.probeResult ? (page.probeResult.sources.display || page.probeResult.sources.niri) : "")
                            }
                            StatusBadge {
                                label: "EDID : " + Devices.sourceLabel(page.probeResult ? page.probeResult.sources.edid : "")
                                tone: Devices.sourceTone(page.probeResult ? page.probeResult.sources.edid : "")
                            }
                            StatusBadge {
                                label: "DDC : " + Devices.sourceLabel(page.probeResult ? page.probeResult.sources.ddc : "")
                                tone: Devices.sourceTone(page.probeResult ? page.probeResult.sources.ddc : "")
                            }
                        }
                    }
                }

                SectionRule {}

                Text {
                    Layout.fillWidth: true
                    text: "SECTIONS"
                    color: page.colors.muted
                    font.pixelSize: 11
                    font.bold: true
                    Layout.leftMargin: 2
                }

                ScrollView {
                    id: railNavScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: railNavScroll.availableWidth
                        spacing: 4
                        Repeater {
                            model: page.sectionsModel
                            delegate: Studio.StudioNavButton {
                                required property var modelData
                                objectName: "navSection_" + modelData.key
                                Layout.fillWidth: true
                                text: modelData.label
                                selected: page.activeSection === modelData.key
                                onClicked: page.selectSection(modelData.key)
                            }
                        }
                    }
                }

                SectionRule {}

                // Compact live status footer in left rail
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        objectName: "scanSummary"
                        Layout.fillWidth: true
                        text: page.scanStats.connected + " écran(s) détecté(s) par Qt"
                              + (page.scanStats.unknownModels ? " · " + page.scanStats.unknownModels + " modèle(s) inconnu(s)" : "")
                              + (page.scanStats.unavailable ? " · " + page.scanStats.unavailable + " entrée(s) indisponible(s)" : "")
                        color: page.colors.muted
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "probeStatus"
                        Layout.fillWidth: true
                        text: page.writeState === "applying" ? "Vérification et application du réglage réel…"
                              : page.writeState === "restoring" ? "Restauration en cours…"
                              : page.writeState === "confirming" ? "Confirmation en cours…"
                              : page.probeBusy ? "Lecture des écrans, EDID et DDC/CI en cours… (jusqu’à 55 s)"
                              : page.probeState === "unavailable" ? "Service Devices indisponible. Redémarrer EdgeDeck."
                              : page.probeState === "timeout" ? "Délai dépassé. Relancer le scan."
                              : page.probeState === "error" ? "Lecture matérielle indisponible. Relancer le scan."
                              : page.probeState === "scheduled" ? "Scan automatique imminent…"
                              : page.probeResult ? (page.probeResult.displayBackend || "Compositeur") + " : "
                                  + Devices.sourceLabel(page.probeResult.sources.display || page.probeResult.sources.niri)
                                  + " · EDID : " + Devices.sourceLabel(page.probeResult.sources.edid)
                                  + " · DDC/CI : " + Devices.sourceLabel(page.probeResult.sources.ddc)
                              : "Scan détaillé non lancé. Seules les données Qt sont disponibles."
                        color: page.colors.muted
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // Column 2: Selected screen header + clearly delimited settings sections
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            spacing: 10

            // Compact header bar for the active display
            Design.EdgeSurface {
                Layout.fillWidth: true
                implicitHeight: headerRow.implicitHeight + 20
                radius: Tokens.cardRadius
                color: page.colors.panel
                border.color: page.colors.border

                RowLayout {
                    id: headerRow
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: page.activeDeckRow
                                ? (page.activeDeckRow.details && page.activeDeckRow.details.model
                                   ? page.activeDeckRow.details.model + " (" + page.activeDeckRow.name + ")"
                                   : "Écran " + page.activeDeckRow.name)
                                : (page.edge.target ? page.edge.target.details.model : "Corsair XENEON EDGE")
                            textFormat: Text.PlainText
                            font.pixelSize: 18
                            font.bold: true
                            color: page.colors.text
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: page.activeDeckIsNonTouch
                                ? "Cible Deck sur écran non tactile (pilotable à la souris). Les réglages matériels ci-dessous restent réservés au XENEON EDGE vérifié."
                                : page.realAvailable
                                  ? "Réglages réels — confirmation obligatoire (20 s). Les capacités non vérifiées restent en lecture seule."
                                  : "Réglages réels indisponibles dans cet environnement."
                            color: page.realAvailable || page.activeDeckIsNonTouch ? page.colors.accentText : page.colors.muted
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                        }
                    }

                    Flow {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 6
                        StatusBadge {
                            label: "Deck : " + (page.activeDeckOutput || "—")
                            tone: page.activeDeck && page.activeDeck.status === "resolved" ? "accent" : "muted"
                        }
                        StatusBadge {
                            visible: !!page.activeDeckRow
                            label: page.activeDeckIsNonTouch ? "Non tactile · souris" : "XENEON EDGE"
                            tone: page.activeDeckIsNonTouch ? "muted" : "accent"
                        }
                        StatusBadge {
                            visible: !!page.selectedMode
                            label: page.selectedMode ? (page.selectedMode.width + "×" + page.selectedMode.height) : ""
                            tone: "muted"
                        }
                        StatusBadge {
                            visible: page.requestedOutput !== page.activeDeckOutput
                            label: "Sélection : " + page.requestedOutput
                            tone: "accent"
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

                    // SECTION 1: Deck target selection (touch or non-touch screens) & Outputs
                    SectionCard {
                        objectName: "sectionDiagnostic"
                        visible: page.activeSection === "all" || page.activeSection === "diagnostic"
                        title: "Cible du Deck & Sorties détectées"
                        subtitle: "Choisir le XENEON EDGE ou un autre écran détecté non tactile comme cible du Deck"
                        badgeText: page.activeDeckIsNonTouch ? "Non tactile · actif" : "Cible Deck"
                        badgeTone: "accent"
                        expanded: page.diagnosticSectionOpen
                        onToggleRequested: page.diagnosticSectionOpen = !page.diagnosticSectionOpen

                        // Direct selector for ANY detected display (Edge or non-touch)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "Écran cible du Deck (tactile ou non tactile)"
                                    color: page.colors.text
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                StatusBadge {
                                    visible: page.nonTouchTargets.length > 0
                                    label: page.nonTouchTargets.length + " non tactile(s)"
                                    tone: "muted"
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                visible: page.deckTargetOptions.length > 0
                                spacing: 8

                                Studio.StudioComboBox {
                                    id: deckTargetCombo
                                    objectName: "deckTargetCombo"
                                    Layout.fillWidth: true
                                    Layout.minimumHeight: 44
                                    font.pixelSize: 13
                                    popupZoom: page.studioZoom
                                    Accessible.name: "Écran cible du Deck"
                                    model: page.deckTargetOptions
                                    textRole: "label"
                                    valueRole: "value"
                                    enabled: page.enabled && page.deckTargetOptions.length > 0
                                    currentIndex: {
                                        const idx = page.deckTargetOptions.findIndex(o => o.value === page.requestedOutput)
                                        if (idx >= 0) return idx
                                        const cur = page.deckTargetOptions.findIndex(o => o.value === page.activeDeckOutput)
                                        return Math.max(0, cur)
                                    }
                                    onActivated: idx => {
                                        if (idx >= 0 && idx < page.deckTargetOptions.length)
                                            page.choose(page.deckTargetOptions[idx].value)
                                    }
                                }

                                Studio.StudioButton {
                                    objectName: "applyDeckTargetButton"
                                    Layout.preferredWidth: 196
                                    Layout.minimumHeight: 44
                                    font.pixelSize: 13
                                    text: page.requestedOutput === page.activeDeckOutput ? "Cible active" : "Utiliser comme Deck"
                                    highlighted: page.canApplyDeckTarget
                                    enabled: page.canApplyDeckTarget
                                    onClicked: page.applyDeckTarget(page.requestedOutput)
                                }
                            }

                            Text {
                                objectName: "nonTouchTargetHint"
                                Layout.fillWidth: true
                                visible: page.selectedIsNonTouch
                                text: "Écran non tactile sélectionné : le Deck peut s’afficher sur cet écran et se pilote entièrement à la souris (clic, molette, glisser)."
                                color: page.colors.accentText
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: !page.predictedStudio && page.inventory.rows.length > 0
                                text: "Attention : aucun autre écran distinct n’est disponible pour séparer la fenêtre Studio."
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

                        // Active target & launch summary card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: summary.implicitHeight + 24
                            radius: Tokens.compactRadius
                            color: page.colors.surface
                            border.width: 1
                            border.color: page.colors.border

                            ColumnLayout {
                                id: summary
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                Text {
                                    Layout.fillWidth: true
                                    text: "Cible active du Deck : " + page.activeDeckOutput + " — " + Devices.status(page.activeDeck)
                                          + (page.activeDeckIsNonTouch ? " (non tactile)" : "")
                                    color: page.colors.text
                                    font.pixelSize: 13
                                    font.bold: true
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Configuration de lancement (EDGE_OUTPUT) : " + page.configuredOutput + " — " + Devices.status(page.currentDeck)
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Sélection en cours : " + page.requestedOutput + " — " + Devices.status(page.candidate)
                                          + " · Studio attendu : " + (page.predictedStudio || "aucun")
                                    color: page.colors.accentText
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Studio.StudioButton {
                                    objectName: "resetDevices"
                                    text: "Revenir à la configuration de lancement (" + page.configuredOutput + ")"
                                    Layout.minimumHeight: 44
                                    Layout.fillWidth: true
                                    font.pixelSize: 13
                                    enabled: page.requestedOutput !== page.configuredOutput || page.activeDeckOutput !== page.configuredOutput
                                    onClicked: {
                                        if (page.applyDeckOutputReal) page.resetDeckTarget()
                                        else page.resetChoice()
                                    }
                                }
                            }
                        }

                        SectionRule {}

                        Text {
                            Layout.fillWidth: true
                            text: "Sorties disponibles (tactiles et non tactiles)"
                            color: page.colors.text
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !page.inventory.rows.length
                            text: "Aucune sortie identifiable."
                            color: page.colors.muted
                            font.pixelSize: 12
                        }

                        Repeater {
                            model: page.inventory.rows
                            delegate: Design.EdgeSurface {
                                id: screenCard
                                required property var modelData
                                readonly property bool isEdgeScreen: !!modelData.details && modelData.details.isEdge === true
                                readonly property bool isActiveTarget: page.activeDeckOutput === modelData.name
                                Layout.fillWidth: true
                                // Preserve the 44 px action plus the two 10 px row margins.
                                Layout.minimumHeight: 64
                                implicitHeight: Math.max(64, entry.implicitHeight + 20)
                                color: page.colors.surface
                                border.color: screenCard.isActiveTarget || page.requestedOutput === screenCard.modelData.name ? page.colors.focus : page.colors.border
                                radius: Tokens.compactRadius
                                RowLayout {
                                    id: entry
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 8
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                color: page.colors.text
                                                font.pixelSize: 14
                                                font.bold: true
                                                text: screenCard.modelData.name + (screenCard.modelData.count > 1 ? " (" + screenCard.modelData.count + " écrans)" : "")
                                                textFormat: Text.PlainText
                                            }
                                            StatusBadge {
                                                label: screenCard.isEdgeScreen ? "XENEON EDGE" : "Non tactile"
                                                tone: screenCard.isEdgeScreen ? "accent" : "muted"
                                            }
                                            StatusBadge {
                                                visible: screenCard.isActiveTarget
                                                label: "Cible active"
                                                tone: "accent"
                                            }
                                            StatusBadge {
                                                visible: page.predictedStudio === screenCard.modelData.name && !screenCard.isActiveTarget
                                                label: "Studio"
                                                tone: "muted"
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            color: page.colors.muted
                                            font.pixelSize: 12
                                            text: Devices.status(screenCard.modelData.deck)
                                                  + (page.edge.target && screenCard.modelData.name === page.edge.target.name ? "" : " · " + Devices.dimensions(screenCard.modelData.deck.target))
                                            wrapMode: Text.Wrap
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            visible: !!screenCard.modelData.details && !!screenCard.modelData.details.model && (!page.edge.target || screenCard.modelData.name !== page.edge.target.name)
                                            text: screenCard.modelData.details ? (screenCard.modelData.details.model || "") : ""
                                            color: screenCard.isEdgeScreen ? page.colors.accentText : page.colors.muted
                                            font.pixelSize: 12
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                        }
                                    }
                                    Studio.StudioButton {
                                        objectName: "choose_" + screenCard.modelData.name
                                        Layout.preferredWidth: 132
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        text: page.requestedOutput === screenCard.modelData.name ? "Sélectionnée" : "Sélectionner"
                                        highlighted: page.requestedOutput === screenCard.modelData.name
                                        enabled: screenCard.modelData.deck.status === "resolved"
                                        onClicked: page.choose(screenCard.modelData.name)
                                    }
                                    Studio.StudioButton {
                                        objectName: "applyDeck_" + screenCard.modelData.name
                                        visible: !!page.applyDeckOutputReal
                                        Layout.preferredWidth: 132
                                        Layout.minimumHeight: 44
                                        font.pixelSize: 13
                                        text: screenCard.isActiveTarget ? "Cible active" : "Définir Deck"
                                        highlighted: !screenCard.isActiveTarget && page.requestedOutput === screenCard.modelData.name
                                        enabled: page.enabled && screenCard.modelData.deck.status === "resolved" && !screenCard.isActiveTarget
                                        onClicked: page.applyDeckTarget(screenCard.modelData.name)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: page.inventory.unnamed > 0
                            text: page.inventory.unnamed + " écran(s) sans nom exploitable, non associable(s)."
                            color: page.colors.muted
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }

                        SectionRule {}

                        // Multi-Deck prerequisites
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: multi.implicitHeight + 24
                            radius: Tokens.compactRadius
                            color: page.colors.surface
                            border.width: 1
                            border.color: page.colors.border

                            ColumnLayout {
                                id: multi
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: "Préconditions multi-Deck (diagnostic)"
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                    }
                                    StatusBadge {
                                        label: page.checks.ready ? "Prêt" : "Incomplet"
                                        tone: page.checks.ready ? "accent" : "muted"
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Cible principale unique : " + (page.checks.candidateResolved ? "oui" : "non")
                                          + "\nSorties distinctes hors Studio : " + page.checks.distinctTargets + " (dont " + page.checks.knownGeometry + " aux dimensions connues)"
                                          + "\nSortie Studio distincte et unique : " + (page.checks.studioResolved ? "oui" : "non")
                                    color: page.colors.text
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: (page.checks.ready ? "Préconditions d’écran réunies." : "Préconditions d’écran non réunies.")
                                          + " Canvas logique 1280 × 360 · Multi-Deck simultané non disponible."
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }

                    // SECTION 2: Display settings (compositor — verified XENEON EDGE)
                    SectionCard {
                        objectName: "sectionDisplay"
                        visible: page.activeSection === "all" || page.activeSection === "display"
                        title: "Affichage réel"
                        subtitle: page.display ? (page.display.backend || "Compositeur") + " · modes vidéo, échelle et orientation" : "Modes vidéo, échelle et orientation"
                        badgeText: page.realAvailable ? "Réel · 20 s" : "Lecture seule"
                        badgeTone: page.realAvailable ? "accent" : "muted"
                        expanded: page.displaySectionOpen
                        onToggleRequested: page.displaySectionOpen = !page.displaySectionOpen

                        // Subsection: Video mode & VRR
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "Mode vidéo"
                                    color: page.colors.text
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    text: page.modes.length ? page.modes.length + " mode(s)" : ""
                                    color: page.colors.muted
                                    font.pixelSize: 12
                                    visible: page.modes.length > 0
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: !page.modes.length
                                text: page.probeResult
                                    ? "Aucun mode vidéo détaillé disponible pour cette session."
                                    : "Modes vidéo et échelle : lancer le scan détaillé."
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
                                    Accessible.name: "Mode vidéo de l’écran"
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
                                    text: "Appliquer"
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
                                    text: "Fréquence variable (VRR)"
                                    color: page.colors.text
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                                Studio.StudioButton {
                                    objectName: "toggleVrrButton"
                                    Layout.minimumHeight: 44
                                    Layout.preferredWidth: 156
                                    font.pixelSize: 13
                                    text: page.display && page.display.vrrEnabled ? "VRR : activé" : "VRR : désactivé"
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
                                    text: "Échelle"
                                    color: page.colors.text
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    text: "Actuelle : " + (page.display && page.display.scale != null ? page.display.scale.toFixed(2) : "—")
                                          + "× · demandée : " + page.draftScale.toFixed(2) + "×"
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
                                    text: "Appliquer"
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
                                    text: "Orientation"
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
                                        ? "Format réel : " + page.rotationGeometry.width + " × " + page.rotationGeometry.height
                                        : "Orientation réelle non vérifiée."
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

                    // SECTION 2: Hardware settings (DDC/CI)
                    SectionCard {
                        objectName: "sectionHardware"
                        visible: page.activeSection === "all" || page.activeSection === "hardware"
                        title: "Réglages matériels réels (DDC/CI)"
                        subtitle: page.ddc
                            ? "Capacités : " + Devices.sourceLabel(page.ddc.capabilityStatus)
                              + " · valeurs : " + Devices.sourceLabel(page.ddc.valueStatus)
                              + " · " + page.ddc.features.filter(f => f.kind).length + " lue(s) / "
                              + page.ddc.features.filter(f => f.declared).length + " annoncée(s)"
                            : page.probeResult
                              ? "Aucun réglage DDC/CI confirmé pour cet écran."
                              : "Lancer le scan détaillé pour lire les réglages de l’écran."
                        badgeText: page.ddc ? "DDC/CI · 20 s" : "Non lu"
                        badgeTone: page.ddc ? "accent" : "muted"
                        expanded: page.hardwareSectionOpen
                        onToggleRequested: page.hardwareSectionOpen = !page.hardwareSectionOpen

                        Text {
                            Layout.fillWidth: true
                            visible: !page.ddcFeaturesVisible.length
                            text: page.probeResult
                                ? "Aucun code VCP actif ou annoncé sur cet écran."
                                : "Lance un scan avec le bouton dédié en haut de la colonne de gauche."
                            color: page.colors.muted
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                        }

                        Repeater {
                            model: page.ddcFeaturesVisible
                            delegate: ColumnLayout {
                                id: featureRow
                                required property var modelData
                                required property int index
                                property real draft: modelData.kind === "continuous" ? modelData.current : 0
                                property string choiceDraft: modelData.kind === "choice" && typeof modelData.current === "string" ? modelData.current : ""
                                readonly property var choiceOptions: Devices.choiceFeatureOptions(modelData)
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
                                        text: featureRow.modelData.label + " (0x" + featureRow.modelData.code + ")"
                                        color: page.colors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    StatusBadge {
                                        visible: featureRow.isReadOnlyInput
                                        label: "Lecture seule"
                                        tone: "muted"
                                    }
                                    Text {
                                        text: featureRow.modelData.kind
                                            ? "Réel : " + Devices.valueLabel(featureRow.modelData.current)
                                              + (featureRow.modelData.kind === "continuous" ? " / " + featureRow.modelData.maximum : "")
                                            : "Annoncé"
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
                                        ? "Lecture seule : changement d’entrée vidéo non réversible."
                                        : !featureRow.modelData.kind
                                          ? "Valeur non confirmée" + (featureRow.modelData.choices.length ? " · options : " + featureRow.modelData.choices.join(", ") : "")
                                          : "Options non transmises par l’écran."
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
                                        text: "Appliquer"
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
                                        Accessible.name: featureRow.modelData.label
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
                                        text: "Appliquer"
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
                            text: "Non confirmés : " + page.ddcFeaturesUnconfirmed.map(f => f.label).join(", ")
                            color: page.colors.muted
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }
                    }

                    // SECTION 3: Technical specifications (Identification & Characteristics)
                    SectionCard {
                        objectName: "sectionSpecs"
                        visible: page.activeSection === "all" || page.activeSection === "specs"
                        title: "Fiche technique"
                        subtitle: "Identification matérielle (EDID / DDC) et caractéristiques d’affichage"
                        badgeText: "Lecture seule"
                        badgeTone: "muted"
                        expanded: page.specsSectionOpen
                        onToggleRequested: page.specsSectionOpen = !page.specsSectionOpen

                        GridLayout {
                            objectName: "informationGrid"
                            Layout.fillWidth: true
                            columns: width >= 520 ? 2 : 1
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
                                        text: "Identification"
                                        color: page.colors.accentText
                                        font.pixelSize: 14
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                    }
                                    Repeater {
                                        model: page.information.identity
                                        delegate: GridLayout {
                                            id: identityRow
                                            required property var modelData
                                            Layout.fillWidth: true
                                            columns: width >= 250 ? 2 : 1
                                            columnSpacing: 10
                                            rowSpacing: 2
                                            Text {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 115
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
                                                Layout.preferredWidth: 140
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
                                        visible: !page.information.identity.length
                                        text: page.probeResult
                                            ? "Aucune information d’identification supplémentaire reçue."
                                            : "Fabricant et série : scan détaillé requis."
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
                                        text: "Caractéristiques"
                                        color: page.colors.accentText
                                        font.pixelSize: 14
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                    }
                                    Repeater {
                                        model: page.information.characteristics
                                        delegate: GridLayout {
                                            id: characteristicsRow
                                            required property var modelData
                                            Layout.fillWidth: true
                                            columns: width >= 250 ? 2 : 1
                                            columnSpacing: 10
                                            rowSpacing: 2
                                            Text {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 115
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
                                                Layout.preferredWidth: 140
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
                                        visible: !page.information.characteristics.length
                                        text: "Aucune donnée disponible pour le moment."
                                        color: page.colors.muted
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: !!page.probeResult && !!page.edge.target && page.information.missing.length > 0
                            text: "Non transmis : " + page.information.missing.join(", ") + "."
                            color: page.colors.muted
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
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
                text: ({confirm:"Réglage réel vérifié. Confirmer sous 20 s ou retour automatique.",restoring:"Restauration en cours…",confirming:"Confirmation en cours…",applied:"Réglage confirmé.",
                        rolled_back:"Réglage précédent restauré.",rollback_failed:"Retour non vérifié : contrôler l’écran et les réglages système.",
                        refused:"Commande refusée : identité ou capacité non confirmée.",error:"Opération interrompue : vérifier l’état réel.",unchanged:"Valeur déjà appliquée."})[page.writeState] || ""
            }
            RowLayout {
                Layout.fillWidth: true
                visible: page.writeState === "confirm"
                spacing: 8
                Studio.StudioButton {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 44
                    font.pixelSize: 14
                    text: "Conserver"
                    highlighted: true
                    onClicked: if (page.decideReal) page.decideReal(true)
                }
                Studio.StudioButton {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 44
                    font.pixelSize: 14
                    text: "Annuler"
                    onClicked: if (page.decideReal) page.decideReal(false)
                }
            }
        }
    }
}

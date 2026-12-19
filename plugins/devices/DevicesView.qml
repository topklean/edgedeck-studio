import QtQuick
import QtQuick.Controls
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
    property string requestedOutput: configuredOutput
    readonly property var colors: studioContext.colors
    readonly property var studioThemeScope: page
    property var probeResult: null
    property string probeState: "idle"
    property bool probeBusy: false
    readonly property var edge: Devices.combinedEdge(screens, Targets.resolveDeck, probeResult)
    readonly property var probeTarget: edge.target && probeResult && probeResult.status === "resolved"
        && probeResult.target && probeResult.target.name === (edge.target.probeName || edge.target.name) ? probeResult.target : null
    readonly property var niri: probeTarget ? probeTarget.niri : null
    readonly property var display: probeTarget ? (probeTarget.display || probeTarget.niri) : null
    readonly property var edid: probeTarget ? probeTarget.edid : null
    readonly property var ddc: probeTarget ? probeTarget.ddc : null
    readonly property var modes: display && Array.isArray(display.modes) ? display.modes : []
    property string simulatedModeId: display && display.currentMode ? display.currentMode : ""
    property real simulatedScale: display && display.scale != null ? display.scale : 1
    property bool simulatedVrr: display && display.vrrEnabled === true
    property var simulatedVcp: ({})
    readonly property var information: Devices.informationRows(edge.target, display, edid, ddc)
    readonly property var selectedMode: Devices.modeById(modes, simulatedModeId)
    onProbeTargetChanged: resetSimulation()
    function resetSimulation() {
        const native = probeTarget ? (probeTarget.display || probeTarget.niri) : null
        simulatedModeId = native && native.currentMode ? native.currentMode : ""
        simulatedScale = native && native.scale !== null ? native.scale : 1
        simulatedVrr = !!native && native.vrrEnabled === true
        simulatedVcp = ({})
    }
    function setMode(id) {
        if (!enabled || probeBusy || !edge.target || !Devices.modeById(modes, id)) return false
        simulatedModeId = id
        return true
    }
    function setScale(value) {
        if (!enabled || probeBusy || !edge.target || !display || display.scale == null ||
            !Number.isFinite(value) || value < 0.5 || value > 4) return false
        simulatedScale = value
        return true
    }
    function setFeature(code, value) {
        if (!enabled || probeBusy || !edge.target || !ddc) return false
        const feature = ddc.features.find(f => f.code === code)
        if (!Devices.validFeatureValue(feature, value)) return false
        const next = Object.assign({}, simulatedVcp)
        next[code] = value
        simulatedVcp = next
        return true
    }
    function featureValue(feature) {
        return Object.prototype.hasOwnProperty.call(simulatedVcp, feature.code) ? simulatedVcp[feature.code] : feature.current
    }
    property int scanRevision: 0
    readonly property var scanStats: Devices.scanStats(screens)
    property int rotationDegrees: 0
    property string rotationIdentity: ""
    readonly property string edgeIdentity: edge.target ? JSON.stringify([edge.target.name, edge.target.details.model, edge.target.details.serialNumber]) : ""
    readonly property var rotationGeometry: Devices.rotationGeometry(
        selectedMode && edge.target ? {capabilities:{width:selectedMode.width,height:selectedMode.height}} : edge.target, rotationDegrees)
    onEdgeIdentityChanged: {
        if (edgeIdentity !== rotationIdentity) {
            rotationDegrees = 0
            rotationIdentity = edgeIdentity
        }
    }
    readonly property var inventory: Devices.describe(screens, Targets.resolveDeck)
    readonly property var currentDeck: Targets.resolveDeck("primary", configuredOutput, screens)
    readonly property var candidate: Targets.resolveDeck("primary", requestedOutput, screens)
    readonly property var predictedStudio: Devices.studioName(requestedOutput, configuredStudio, screens)
    readonly property var checks: Devices.prerequisites(inventory.rows, predictedStudio, candidate)
    enabled: studioContext.active && studioContext.windowVisible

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
        if (!enabled || probeBusy) return false
        scanRevision = scanRevision === 2147483647 ? 0 : scanRevision + 1
        return true
    }

    function setRotation(degrees) {
        const target = selectedMode && edge.target ? {capabilities:{width:selectedMode.width,height:selectedMode.height}} : edge.target
        if (!enabled || probeBusy || edge.status !== "resolved" || !Devices.validRotation(degrees)
                || !Devices.rotationGeometry(target, degrees)) return false
        rotationDegrees = degrees
        rotationIdentity = edgeIdentity
        return true
    }

    Flickable {
        id: viewport
        objectName: "devicesViewport"
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight + 24
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
            id: scroll
            policy: ScrollBar.AsNeeded
            contentItem: Rectangle {
                implicitWidth: 8; implicitHeight: 40
                radius: Tokens.compactRadius
                color: scroll.pressed || scroll.hovered ? page.colors.accentText : page.colors.muted
            }
            background: Rectangle { color: page.colors.panel; radius: Tokens.compactRadius }
        }

        ColumnLayout {
            id: body
            x: 12; y: 12
            width: Math.max(0, viewport.width - 36)
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: page.edge.target ? page.edge.target.details.model : "Corsair XENEON EDGE"
                textFormat: Text.PlainText
                font.pixelSize: 26; font.bold: true
                color: page.colors.text; wrapMode: Text.Wrap
            }
            Text {
                objectName: "edgeStatus"
                Layout.fillWidth: true
                text: Devices.scanStatus(page.scanStats, page.edge)
                color: page.edge.status === "resolved" ? page.colors.accentText : page.colors.muted
                font.pixelSize: 18; wrapMode: Text.Wrap; textFormat: Text.PlainText
            }
            Studio.StudioButton {
                objectName: "scanDevices"
                Layout.fillWidth: true
                Layout.minimumHeight: 48
                font.pixelSize: 17
                text: page.probeBusy ? "Scan en cours…" : page.probeResult ? "Relancer le scan détaillé" : "Scanner les écrans"
                highlighted: !page.probeBusy && !page.probeResult
                enabled: !page.probeBusy
                onClicked: page.requestScan()
            }
            Text {
                objectName: "scanSummary"
                Layout.fillWidth: true
                text: page.scanStats.connected + " écran(s) détecté(s) par Qt"
                      + (page.scanStats.unknownModels ? " · " + page.scanStats.unknownModels + " modèle(s) inconnu(s)" : "")
                      + (page.scanStats.unavailable ? " · " + page.scanStats.unavailable + " entrée(s) indisponible(s)" : "")
                color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
            }
            Text {
                objectName: "probeStatus"
                Layout.fillWidth: true
                text: page.probeBusy ? "Lecture des écrans, EDID et DDC/CI en cours… (jusqu’à 55 s)"
                      : page.probeState === "timeout" ? "Délai dépassé. Relancer le scan."
                      : page.probeState === "error" ? "Lecture matérielle indisponible. Relancer le scan."
                      : page.probeState === "scheduled" ? "Scan automatique imminent…"
                      : page.probeResult ? (page.probeResult.displayBackend || "Compositeur") + " : "
                          + Devices.sourceLabel(page.probeResult.sources.display || page.probeResult.sources.niri)
                          + "  ·  EDID : " + Devices.sourceLabel(page.probeResult.sources.edid)
                          + "  ·  DDC/CI : " + Devices.sourceLabel(page.probeResult.sources.ddc)
                      : "Scan détaillé non lancé. Seules les données Qt sont disponibles."
                color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap
            }
            GridLayout {
                objectName: "informationGrid"
                Layout.fillWidth: true
                columns: width >= 740 ? 2 : 1
                columnSpacing: 12; rowSpacing: 12
                Design.EdgeSurface {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: identity.implicitHeight + 32
                    radius: Tokens.cardRadius
                    color: page.colors.panel; border.color: page.colors.border
                    ColumnLayout {
                        id: identity
                        anchors.fill: parent; anchors.margins: 16
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: "Identification"
                            color: page.colors.text; font.pixelSize: 20; font.bold: true
                            wrapMode: Text.Wrap
                        }
                        Repeater {
                            model: page.information.identity
                            delegate: GridLayout {
                                id: infoRow
                                required property var modelData
                                Layout.fillWidth: true
                                columns: width >= 300 ? 2 : 1
                                columnSpacing: 12; rowSpacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 130
                                    Layout.alignment: Qt.AlignTop
                                    text: infoRow.modelData.label
                                    color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    objectName: "value_" + infoRow.modelData.label
                                    Layout.preferredWidth: 180
                                    text: infoRow.modelData.value
                                    color: page.colors.text; font.pixelSize: 18; font.bold: true
                                    wrapMode: Text.Wrap; textFormat: Text.PlainText
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !page.information.identity.length
                            text: page.probeResult ? "Aucune information d’identification supplémentaire reçue." : "Fabricant et série : scan détaillé requis."
                            color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap
                        }
                    }
                }
                Design.EdgeSurface {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: characteristics.implicitHeight + 32
                    radius: Tokens.cardRadius
                    color: page.colors.panel; border.color: page.colors.border
                    ColumnLayout {
                        id: characteristics
                        anchors.fill: parent; anchors.margins: 16
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: "Caractéristiques"
                            color: page.colors.text; font.pixelSize: 20; font.bold: true
                            wrapMode: Text.Wrap
                        }
                        Repeater {
                            model: page.information.characteristics
                            delegate: GridLayout {
                                id: infoRow
                                required property var modelData
                                Layout.fillWidth: true
                                columns: width >= 300 ? 2 : 1
                                columnSpacing: 12; rowSpacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 130
                                    Layout.alignment: Qt.AlignTop
                                    text: infoRow.modelData.label
                                    color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    objectName: "value_" + infoRow.modelData.label
                                    Layout.preferredWidth: 180
                                    text: infoRow.modelData.value
                                    color: page.colors.text; font.pixelSize: 18; font.bold: true
                                    wrapMode: Text.Wrap; textFormat: Text.PlainText
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !page.information.characteristics.length
                            text: "Aucune donnée disponible pour le moment."
                            color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: !!page.probeResult && !!page.edge.target && page.information.missing.length > 0
                text: "Non transmis : " + page.information.missing.join(", ") + "."
                color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
            }
            Text {
                Layout.fillWidth: true
                text: "Simulation uniquement — aucune modification du matériel ou des sorties."
                color: page.colors.accentText; font.pixelSize: 16; font.bold: true; wrapMode: Text.Wrap
            }
            Design.EdgeSurface {
                Layout.fillWidth: true
                implicitHeight: displaySettings.implicitHeight + 32
                radius: Tokens.cardRadius
                color: page.colors.panel; border.color: page.colors.border
                ColumnLayout {
                    id: displaySettings
                    anchors.fill: parent; anchors.margins: 16
                    spacing: 12
                    Text {
                        Layout.fillWidth: true
                        text: "Affichage · simulation"
                        color: page.colors.text; font.pixelSize: 20; font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: page.modes.length ? "Mode vidéo · " + page.modes.length + " modes disponibles" : page.probeResult ? "Aucun mode vidéo détaillé disponible pour cette session." : "Modes vidéo et échelle : lancer le scan détaillé."
                        color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: page.modes.length > 0
                        Repeater {
                            model: page.modes
                            delegate: Studio.StudioButton {
                                required property var modelData
                                width: Math.min(implicitWidth, Math.max(0, parent.width)); height: 44
                                text: Devices.modeLabel(modelData) + (modelData.id === page.display.currentMode ? " · actuel" : modelData.preferred ? " · préféré" : "")
                                font.pixelSize: 15
                                highlighted: page.simulatedModeId === modelData.id
                                enabled: !page.probeBusy && !!page.edge.target
                                onClicked: page.setMode(modelData.id)
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Échelle simulée : " + page.simulatedScale.toFixed(2) + "×"
                        color: page.colors.text; font.pixelSize: 16
                        visible: !!page.display && page.display.scale != null
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true; Layout.minimumHeight: 44
                        visible: !!page.display && page.display.scale != null
                        enabled: visible && !page.probeBusy && !!page.edge.target
                        from: 0.5; to: 4; stepSize: 0.05
                        value: page.simulatedScale
                        onMoved: page.setScale(value)
                    }
                    Studio.StudioButton {
                        Layout.minimumHeight: 44; Layout.fillWidth: true
                        visible: !!page.display && page.display.vrrSupported === true
                        enabled: !page.probeBusy && !!page.edge.target
                        text: "VRR simulé : " + (page.simulatedVrr ? "activé" : "désactivé")
                        highlighted: page.simulatedVrr
                        onClicked: page.simulatedVrr = !page.simulatedVrr
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Orientation"
                        color: page.colors.text; font.pixelSize: 16; font.bold: true
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [0, 90, -90, 180, -180]
                            delegate: Studio.StudioButton {
                                required property int modelData
                                objectName: "rotate_" + modelData
                                width: Math.max(76, implicitWidth); height: 48
                                font.pixelSize: 16
                                text: (modelData > 0 ? "+" : "") + modelData + "°"
                                highlighted: page.rotationDegrees === modelData
                                enabled: !page.probeBusy && !!page.rotationGeometry
                                onClicked: page.setRotation(modelData)
                            }
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 128
                        visible: !!page.rotationGeometry
                        Rectangle {
                            readonly property real previewScale: page.rotationGeometry
                                ? Math.min(Math.max(0, parent.width - 8) / page.rotationGeometry.width,
                                           120 / page.rotationGeometry.height) : 0
                            anchors.centerIn: parent
                            width: page.rotationGeometry ? page.rotationGeometry.width * previewScale : 0
                            height: page.rotationGeometry ? page.rotationGeometry.height * previewScale : 0
                            radius: Tokens.compactRadius
                            color: page.colors.surface; border.color: page.colors.focus
                            Text {
                                anchors.centerIn: parent
                                text: "↑"
                                rotation: page.rotationDegrees
                                color: page.colors.accentText; font.pixelSize: 20; font.bold: true
                            }
                        }
                    }
                    Text {
                        objectName: "rotationDimensions"
                        Layout.fillWidth: true
                        text: page.rotationGeometry ? "Format simulé : " + page.rotationGeometry.width + " × " + page.rotationGeometry.height
                              : "Aperçu indisponible : Edge unique et dimensions connues requis."
                        color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap
                    }
                }
            }
            Design.EdgeSurface {
                Layout.fillWidth: true
                implicitHeight: hardwareSettings.implicitHeight + 32
                radius: Tokens.cardRadius
                color: page.colors.panel; border.color: page.colors.border
                ColumnLayout {
                    id: hardwareSettings
                    anchors.fill: parent; anchors.margins: 16
                    spacing: 12
                    Text {
                        Layout.fillWidth: true
                        text: "Réglages matériels · simulation"
                        color: page.colors.text; font.pixelSize: 20; font.bold: true; wrapMode: Text.Wrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: page.ddc ? "Capacités : " + Devices.sourceLabel(page.ddc.capabilityStatus)
                              + " · valeurs : " + Devices.sourceLabel(page.ddc.valueStatus)
                              : page.probeResult ? "Aucun réglage DDC/CI confirmé pour cet écran." : "Lancer le scan détaillé pour lire les réglages de l’écran."
                        color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !!page.ddc
                        text: page.ddc ? page.ddc.features.filter(f => f.kind).length + " valeur(s) lue(s) · "
                              + page.ddc.features.filter(f => f.declared).length + " code(s) annoncé(s)" : ""
                        color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
                    }
                    Repeater {
                        model: page.ddc ? page.ddc.features.filter(f => f.kind || f.declared) : []
                        delegate: ColumnLayout {
                            id: featureRow
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 8
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 1
                                color: page.colors.border
                            }
                            Text {
                                Layout.fillWidth: true
                                text: featureRow.modelData.label + " (0x" + featureRow.modelData.code + ")"
                                color: page.colors.text; font.pixelSize: 17; font.bold: true; wrapMode: Text.Wrap; textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                text: featureRow.modelData.kind
                                      ? "Réel : " + Devices.valueLabel(featureRow.modelData.current)
                                        + (featureRow.modelData.kind === "continuous" ? " / " + featureRow.modelData.maximum : "")
                                        + (featureRow.modelData.kind === "choice" && !featureRow.modelData.choices.length
                                           ? " · options non transmises" : "     ·     Simulé : " + Devices.valueLabel(page.featureValue(featureRow.modelData)))
                                      : "Annoncé · valeur non confirmée" + (featureRow.modelData.choices.length ? " · options : " + featureRow.modelData.choices.join(", ") : "")
                                color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap; textFormat: Text.PlainText
                            }
                            Studio.StudioSlider {
                                Layout.fillWidth: true; Layout.minimumHeight: 44
                                visible: featureRow.modelData.kind === "continuous"
                                enabled: visible && !page.probeBusy && !!page.edge.target
                                from: 0; to: visible ? featureRow.modelData.maximum : 1; stepSize: 1
                                value: visible ? page.featureValue(featureRow.modelData) : 0
                                onMoved: page.setFeature(featureRow.modelData.code, Math.round(value))
                            }
                            Flow {
                                Layout.fillWidth: true
                                visible: featureRow.modelData.kind === "choice" && featureRow.modelData.choices.length > 0
                                spacing: 6
                                Repeater {
                                    model: featureRow.modelData.kind === "choice" ? featureRow.modelData.choices : []
                                    delegate: Studio.StudioButton {
                                        required property string modelData
                                        width: Math.max(76, implicitWidth); height: 48
                                        font.pixelSize: 15
                                        text: "0x" + modelData
                                        highlighted: page.featureValue(featureRow.modelData) === modelData
                                        enabled: !page.probeBusy && !!page.edge.target
                                        onClicked: page.setFeature(featureRow.modelData.code, modelData)
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !!page.ddc && page.ddc.features.some(f => !f.kind && !f.declared)
                        text: page.ddc ? "Non confirmés : " + page.ddc.features.filter(f => !f.kind && !f.declared).map(f => f.label).join(", ") : ""
                        color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
                    }
                    Studio.StudioButton {
                        Layout.fillWidth: true; Layout.minimumHeight: 48
                        font.pixelSize: 16
                        text: "Réinitialiser la simulation"
                        enabled: !page.probeBusy && !!page.edge.target
                        onClicked: { page.resetSimulation(); page.setRotation(0) }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: "Association du Deck · diagnostic"
                color: page.colors.text; font.pixelSize: 20; font.bold: true
                wrapMode: Text.Wrap
            }
            Text {
                Layout.fillWidth: true
                text: "Canvas logique 1280 × 360 · cible réelle définie par EDGE_OUTPUT au lancement. Tactile non vérifié."
                color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
            }
            Design.EdgeSurface {
                Layout.fillWidth: true
                implicitHeight: summary.implicitHeight + 24
                radius: Tokens.cardRadius
                color: page.colors.panel; border.color: page.colors.border
                ColumnLayout {
                    id: summary
                    anchors.fill: parent; anchors.margins: 12
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "Configuration de lancement : " + page.configuredOutput + " — " + Devices.status(page.currentDeck)
                        color: page.colors.text; font.pixelSize: 16; font.bold: true
                        wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Association simulée : " + page.requestedOutput + " — " + Devices.status(page.candidate)
                        color: page.colors.accentText; font.pixelSize: 15
                        wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Studio demandé : " + page.configuredStudio + " · Studio attendu pour cette association : " + (page.predictedStudio || "aucun")
                        color: page.colors.muted; font.pixelSize: 14
                        wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Studio.StudioButton {
                        objectName: "resetDevices"
                        text: "Revenir à la configuration de lancement"
                        Layout.minimumHeight: 44
                        Layout.fillWidth: true
                        enabled: page.requestedOutput !== page.configuredOutput
                        onClicked: page.resetChoice()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: "Sorties disponibles"
                color: page.colors.text; font.pixelSize: 20; font.bold: true
            }
            Text {
                Layout.fillWidth: true
                visible: !page.inventory.rows.length
                text: "Aucune sortie identifiable."
                color: page.colors.muted; font.pixelSize: 14
            }
            Repeater {
                model: page.inventory.rows
                delegate: Design.EdgeSurface {
                    id: screenCard
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: entry.implicitHeight + 20
                    color: page.colors.panel
                    border.color: page.requestedOutput === screenCard.modelData.name ? page.colors.focus : page.colors.border
                    radius: Tokens.cardRadius
                    RowLayout {
                        id: entry
                        anchors.fill: parent; anchors.margins: 10
                        spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                color: page.colors.text; font.pixelSize: 16; font.bold: true
                                text: screenCard.modelData.name + (screenCard.modelData.count > 1 ? " (" + screenCard.modelData.count + " écrans)" : "")
                                wrapMode: Text.Wrap; textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                color: page.colors.muted; font.pixelSize: 14
                                text: Devices.status(screenCard.modelData.deck) + (page.edge.target && screenCard.modelData.name === page.edge.target.name ? "" : " · " + Devices.dimensions(screenCard.modelData.deck.target))
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                visible: !!screenCard.modelData.details && !!screenCard.modelData.details.model && (!page.edge.target || screenCard.modelData.name !== page.edge.target.name)
                                text: screenCard.modelData.details ? (screenCard.modelData.details.model || "") : ""
                                color: screenCard.modelData.details && screenCard.modelData.details.isEdge ? page.colors.accentText : page.colors.muted
                                font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText
                            }
                        }
                        Studio.StudioButton {
                            objectName: "choose_" + screenCard.modelData.name
                            Layout.preferredWidth: 150; Layout.minimumHeight: 44
                            text: page.requestedOutput === screenCard.modelData.name ? "Sélectionnée" : "Associer (test)"
                            highlighted: page.requestedOutput === screenCard.modelData.name
                            enabled: screenCard.modelData.deck.status === "resolved"
                            onClicked: page.choose(screenCard.modelData.name)
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: page.inventory.unnamed > 0
                text: page.inventory.unnamed + " écran(s) sans nom exploitable, non associable(s)."
                color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
            }
            Design.EdgeSurface {
                Layout.fillWidth: true
                implicitHeight: multi.implicitHeight + 24
                radius: Tokens.cardRadius
                color: page.colors.panel; border.color: page.colors.border
                ColumnLayout {
                    id: multi
                    anchors.fill: parent; anchors.margins: 12
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "Préconditions multi-Deck (diagnostic)"
                        color: page.colors.text; font.pixelSize: 17; font.bold: true
                        wrapMode: Text.Wrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Cible principale unique : " + (page.checks.candidateResolved ? "oui" : "non")
                              + "\nSorties distinctes hors Studio : " + page.checks.distinctTargets + " (dont " + page.checks.knownGeometry + " aux dimensions connues)"
                              + "\nSortie Studio distincte et unique : " + (page.checks.studioResolved ? "oui" : "non")
                        color: page.colors.text; font.pixelSize: 14; wrapMode: Text.Wrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (page.checks.ready ? "Préconditions d’écran réunies." : "Préconditions d’écran non réunies.")
                              + " Multi-Deck effectif non disponible : isolation des instances, ressources, rendu et tactile à qualifier."
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}

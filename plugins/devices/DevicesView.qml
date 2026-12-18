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
        && probeResult.target && probeResult.target.name === edge.target.name ? probeResult.target : null
    readonly property var niri: probeTarget ? probeTarget.niri : null
    readonly property var edid: probeTarget ? probeTarget.edid : null
    readonly property var ddc: probeTarget ? probeTarget.ddc : null
    readonly property var modes: niri && Array.isArray(niri.modes) ? niri.modes : []
    property string simulatedModeId: niri && niri.currentMode ? niri.currentMode : ""
    property real simulatedScale: niri && niri.scale !== null ? niri.scale : 1
    property bool simulatedVrr: niri && niri.vrrEnabled === true
    property var simulatedVcp: ({})
    readonly property var selectedMode: Devices.modeById(modes, simulatedModeId)
    onProbeTargetChanged: resetSimulation()
    function resetSimulation() {
        const native = probeTarget ? probeTarget.niri : null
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
        if (!enabled || probeBusy || !edge.target || !niri || niri.scale === null ||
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
                text: "Devices — écrans natifs"
                font.pixelSize: 22; font.bold: true
                color: page.colors.text; wrapMode: Text.Wrap
            }
            Text {
                Layout.fillWidth: true
                text: "Deck principal · canvas logique 1280 × 360. Association de test en mémoire uniquement : aucune modification des fenêtres, des réglages ou des sorties. Le choix réel reste défini par EDGE_OUTPUT au lancement."
                font.pixelSize: 14; color: page.colors.muted; wrapMode: Text.Wrap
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

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "Sorties disponibles"
                        color: page.colors.text; font.pixelSize: 17; font.bold: true
                        wrapMode: Text.Wrap
                    }
                    Text {
                        objectName: "scanSummary"
                        Layout.fillWidth: true
                        text: page.scanStats.connected + " écran(s) détecté(s) par Qt"
                              + (page.scanStats.unknownModels ? " · " + page.scanStats.unknownModels + " modèle(s) inconnu(s)" : "")
                              + (page.scanStats.unavailable ? " · " + page.scanStats.unavailable + " entrée(s) indisponible(s)" : "")
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
                    }
                }
                Studio.StudioButton {
                    objectName: "scanDevices"
                    text: page.probeBusy ? "Scan en cours…" : "Scanner les écrans"
                    enabled: !page.probeBusy
                    Layout.minimumHeight: 44
                    Layout.preferredWidth: implicitWidth
                    onClicked: page.requestScan()
                }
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
                                text: Devices.status(screenCard.modelData.deck) + " · " + Devices.dimensions(screenCard.modelData.deck.target) + " · Tactile inconnu"
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                visible: !!screenCard.modelData.details && !!screenCard.modelData.details.model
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
                implicitHeight: edgeSummary.implicitHeight + 24
                radius: Tokens.cardRadius
                color: page.colors.panel; border.color: page.colors.border
                ColumnLayout {
                    id: edgeSummary
                    anchors.fill: parent; anchors.margins: 12
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "Corsair XENEON EDGE · Identification"
                        color: page.colors.text; font.pixelSize: 17; font.bold: true
                        wrapMode: Text.Wrap
                    }
                    Text {
                        objectName: "edgeStatus"
                        Layout.fillWidth: true
                        text: Devices.scanStatus(page.scanStats, page.edge)
                        color: page.edge.status === "resolved" ? page.colors.accentText : page.colors.muted
                        font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: page.probeState === "loading" ? "Lecture Niri, EDID et DDC/CI en cours…"
                              : page.probeState === "timeout" ? "Délai du scan dépassé. Relancer le scan."
                              : page.probeState === "error" ? "Lecture matérielle indisponible. Relancer le scan."
                              : page.probeResult ? "Niri : " + Devices.sourceLabel(page.probeResult.sources.niri)
                                  + " · EDID : " + Devices.sourceLabel(page.probeResult.sources.edid)
                                  + " · DDC/CI : " + Devices.sourceLabel(page.probeResult.sources.ddc)
                              : "Scanner les écrans pour lire Niri, EDID et DDC/CI."
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
                    }
                    Text {
                        objectName: "edgeCharacteristics"
                        Layout.fillWidth: true
                        visible: page.edge.status === "resolved"
                        text: !page.edge.target ? "" : "Connecteur : " + page.edge.target.name
                              + "\nFabricant (Niri/DDC) : " + Devices.valueLabel(page.niri && page.niri.manufacturer || page.ddc && page.ddc.manufacturer)
                              + "\nModèle : " + page.edge.target.details.model
                              + "\nN° de série : " + (page.edge.target.details.serialNumber || "Inconnu")
                              + (page.edge.target.details.serialSource ? " (" + page.edge.target.details.serialSource + ")" : "")
                              + (page.edid ? "\nID fabricant EDID : " + Devices.valueLabel(page.edid.manufacturerId)
                                  + " · Produit : " + Devices.valueLabel(page.edid.productCode)
                                  + "\nSérie binaire EDID : " + Devices.valueLabel(page.edid.binarySerial)
                                  + "\nFabrication déclarée par EDID : " + page.edid.year + " · semaine " + Devices.valueLabel(page.edid.week)
                                  + "\nEDID " + page.edid.version + " · extensions valides " + page.edid.validExtensions + "/" + page.edid.extensionCount
                                  + " · " + (page.edid.digital ? "numérique" : "analogique") + " · gamma " + Devices.valueLabel(page.edid.gamma)
                                  : page.ddc ? "\nProduit (DDC) : " + Devices.valueLabel(page.ddc.productCode)
                                      + " · série binaire : " + Devices.valueLabel(page.ddc.binarySerial)
                                      + "\nFabrication déclarée (DDC) : " + Devices.valueLabel(page.ddc.manufactureDate) : "")
                              + (page.ddc ? "\nBus : /dev/i2c-" + page.ddc.bus + " · " + page.ddc.connector + " · MCCS/VCP " + Devices.valueLabel(page.ddc.vcpVersion) : "")
                              + "\nDimensions Qt : " + Devices.dimensions(page.edge.target)
                              + "\nFacteur d’échelle : " + Devices.metric(page.edge.target.details.scale, "×")
                              + "\nDensité physique : " + Devices.metric(page.edge.target.details.density, " px/mm")
                              + "\nTactile : inconnu"
                        color: page.colors.text; font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Caractéristiques"
                        color: page.colors.text; font.pixelSize: 17; font.bold: true
                    }
                    Text {
                        objectName: "nativeCharacteristics"
                        Layout.fillWidth: true
                        text: "Taille physique : " + Devices.pairLabel(page.niri && page.niri.physicalMm || page.edid && page.edid.physicalMm, " mm")
                              + "\nMode actuel (Niri) : " + Devices.modeLabel(Devices.modeById(page.modes, page.niri && page.niri.currentMode))
                              + "\nMode préféré : " + Devices.modeLabel(page.modes.find(m => m.preferred) || (page.edid && page.edid.preferredTiming))
                              + "\nModes vidéo Niri : " + (page.niri ? page.modes.length : "Inconnus")
                              + "\nVRR : " + (!page.niri || page.niri.vrrSupported === null ? "Inconnu" : page.niri.vrrSupported ? "Supporté" : "Non supporté")
                              + "\nProfondeur maximale (Niri) : " + Devices.valueLabel(page.niri && page.niri.maxBpc)
                              + "\nPosition logique : " + Devices.pairLabel(page.niri && page.niri.position, "")
                              + "\nTaille logique : " + Devices.pairLabel(page.niri && page.niri.logicalSize, "")
                              + "\nÉchelle réelle : " + Devices.valueLabel(page.niri && page.niri.scale)
                              + " · Transformation réelle : " + Devices.valueLabel(page.niri && page.niri.transform)
                        color: page.colors.text; font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Affichage · simulation"
                        color: page.colors.text; font.pixelSize: 17; font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Mode simulé : " + Devices.modeLabel(page.selectedMode)
                              + (page.niri ? "" : " · Scanner pour lire les modes Niri.")
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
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
                                text: Devices.modeLabel(modelData) + (modelData.preferred ? " · préféré" : "")
                                highlighted: page.simulatedModeId === modelData.id
                                enabled: !page.probeBusy && !!page.edge.target
                                onClicked: page.setMode(modelData.id)
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Échelle simulée : " + page.simulatedScale.toFixed(2) + "×"
                        color: page.colors.text; font.pixelSize: 14
                        visible: !!page.niri && page.niri.scale !== null
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true; Layout.minimumHeight: 44
                        visible: !!page.niri && page.niri.scale !== null
                        enabled: visible && !page.probeBusy && !!page.edge.target
                        from: 0.5; to: 4; stepSize: 0.05
                        value: page.simulatedScale
                        onMoved: page.setScale(value)
                    }
                    Studio.StudioButton {
                        Layout.minimumHeight: 44; Layout.fillWidth: true
                        visible: !!page.niri && page.niri.vrrSupported === true
                        enabled: !page.probeBusy && !!page.edge.target
                        text: "VRR simulé : " + (page.simulatedVrr ? "activé" : "désactivé")
                        highlighted: page.simulatedVrr
                        onClicked: page.simulatedVrr = !page.simulatedVrr
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Rotation (aperçu)"
                        color: page.colors.text; font.pixelSize: 16; font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Orientation simulée à partir du format paysage. Ne modifie pas la sortie réelle."
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [0, 90, -90, 180, -180]
                            delegate: Studio.StudioButton {
                                required property int modelData
                                objectName: "rotate_" + modelData
                                width: Math.max(70, implicitWidth); height: 44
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
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Réglages matériels · simulation"
                        color: page.colors.text; font.pixelSize: 17; font.bold: true; wrapMode: Text.Wrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: page.ddc ? "VCP déclarés : " + (page.ddc.features.filter(f => f.declared).map(f => f.code + (f.choices.length ? " (" + f.choices.join("/") + ")" : "")).join(", ") || "Inconnus")
                              + "\nCapacités : " + Devices.sourceLabel(page.ddc.capabilityStatus) + " · valeurs : " + Devices.sourceLabel(page.ddc.valueStatus)
                              : "DDC/CI non disponible pour ce connecteur. Aucun réglage matériel confirmé."
                        color: page.colors.muted; font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText
                    }
                    Repeater {
                        model: page.ddc ? page.ddc.features.filter(f => f.kind || ["10","12","13","16","18","1A","6B","87","14","60"].includes(f.code)) : []
                        delegate: ColumnLayout {
                            id: featureRow
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true
                                text: featureRow.modelData.label + " (" + featureRow.modelData.code + ") — réel : " + Devices.valueLabel(featureRow.modelData.current)
                                      + (featureRow.modelData.kind === "continuous" ? " / " + featureRow.modelData.maximum : "")
                                      + (featureRow.modelData.kind ? " · simulation : " + Devices.valueLabel(page.featureValue(featureRow.modelData)) : " · non confirmé")
                                color: featureRow.modelData.kind ? page.colors.text : page.colors.muted
                                font.pixelSize: 14; wrapMode: Text.Wrap; textFormat: Text.PlainText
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
                                        width: Math.max(60, implicitWidth); height: 44
                                        text: "0x" + modelData
                                        highlighted: page.featureValue(featureRow.modelData) === modelData
                                        enabled: !page.probeBusy && !!page.edge.target
                                        onClicked: page.setFeature(featureRow.modelData.code, modelData)
                                    }
                                }
                            }
                        }
                    }
                    Studio.StudioButton {
                        Layout.fillWidth: true; Layout.minimumHeight: 44
                        text: "Réinitialiser la simulation"
                        enabled: !page.probeBusy && !!page.edge.target
                        onClicked: { page.resetSimulation(); page.setRotation(0) }
                    }
                }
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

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
    readonly property var information: Devices.informationRows(edge.target, display, edid, ddc)
    readonly property var selectedMode: Devices.modeById(modes, display && display.currentMode)
    readonly property var rotationDegrees: Devices.orientation(display && display.transform)
    readonly property var rotationGeometry: rotationDegrees === null ? null : Devices.rotationGeometry(
        selectedMode && edge.target ? {capabilities:{width:selectedMode.width,height:selectedMode.height}} : edge.target, rotationDegrees === 270 ? -90 : rotationDegrees)
    onProbeTargetChanged: draftScale = display && display.scale != null ? display.scale : 1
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
        if (!enabled || !scanAvailable || probeBusy) return false
        scanRevision = scanRevision === 2147483647 ? 0 : scanRevision + 1
        return true
    }

    Flickable {
        id: viewport
        objectName: "devicesViewport"
        anchors.fill: parent
        anchors.bottomMargin: confirmation.visible ? confirmation.height : 0
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight + 24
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
                implicitWidth: 5; implicitHeight: 24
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
            x: 12; y: 12
            width: Math.max(0, viewport.width - 30)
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
                text: page.probeBusy ? "Opération en cours…" : page.probeResult ? "Relancer le scan détaillé" : "Scanner les écrans"
                highlighted: page.scanAvailable && !page.probeBusy && !page.probeResult
                enabled: page.scanAvailable && !page.probeBusy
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
                                id: identityRow
                                required property var modelData
                                Layout.fillWidth: true
                                columns: width >= 300 ? 2 : 1
                                columnSpacing: 12; rowSpacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 130
                                    Layout.alignment: Qt.AlignTop
                                    text: identityRow.modelData.label
                                    color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    objectName: "value_" + identityRow.modelData.label
                                    Layout.preferredWidth: 180
                                    text: identityRow.modelData.value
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
                                id: characteristicsRow
                                required property var modelData
                                Layout.fillWidth: true
                                columns: width >= 300 ? 2 : 1
                                columnSpacing: 12; rowSpacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 130
                                    Layout.alignment: Qt.AlignTop
                                    text: characteristicsRow.modelData.label
                                    color: page.colors.muted; font.pixelSize: 15; wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    objectName: "value_" + characteristicsRow.modelData.label
                                    Layout.preferredWidth: 180
                                    text: characteristicsRow.modelData.value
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
                text: page.realAvailable ? "Réglages réels — confirmation obligatoire. Les capacités non vérifiées restent en lecture seule." : "Réglages réels indisponibles dans cet environnement."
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
                        text: "Affichage réel"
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
                                highlighted: page.display.currentMode === modelData.id
                                enabled: page.canWrite("mode", modelData.id, "")
                                onClicked: page.setMode(modelData.id)
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Échelle actuelle : " + (page.display && page.display.scale != null ? page.display.scale.toFixed(2) : "—") + "× · demandée : " + page.draftScale.toFixed(2) + "×"
                        color: page.colors.text; font.pixelSize: 16
                        visible: !!page.display && page.display.scale != null
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true; Layout.minimumHeight: 44
                        visible: !!page.display && page.display.scale != null
                        enabled: visible && page.canWrite("scale", page.draftScale, "")
                        from: 0.5; to: 4; stepSize: 0.05
                        value: page.draftScale
                        onMoved: page.draftScale = value
                    }
                    Studio.StudioButton {
                        Layout.minimumHeight: 44; Layout.fillWidth: true
                        visible: !!page.display && page.display.scale != null
                        enabled: page.canWrite("scale", page.draftScale, "") && page.draftScale !== page.display.scale
                        text: "Appliquer l’échelle"
                        onClicked: page.setScale(page.draftScale)
                    }
                    Studio.StudioButton {
                        Layout.minimumHeight: 44; Layout.fillWidth: true
                        visible: !!page.display && page.display.vrrSupported === true
                        enabled: !!page.display && page.canWrite("vrr", !page.display.vrrEnabled, "")
                        text: "VRR réel : " + (page.display && page.display.vrrEnabled ? "activé" : "désactivé")
                        highlighted: !!page.display && page.display.vrrEnabled === true
                        onClicked: page.write("vrr", !page.display.vrrEnabled, "")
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
                                highlighted: page.rotationDegrees !== null && page.rotationDegrees === ((modelData + 360) % 360)
                                enabled: page.canWrite("rotation", modelData, "")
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
                                rotation: page.rotationDegrees === null ? 0 : -page.rotationDegrees
                                color: page.colors.accentText; font.pixelSize: 20; font.bold: true
                            }
                        }
                    }
                    Text {
                        objectName: "rotationDimensions"
                        Layout.fillWidth: true
                        text: page.rotationGeometry ? "Format réel : " + page.rotationGeometry.width + " × " + page.rotationGeometry.height
                              : "Orientation réelle non vérifiée."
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
                        text: "Réglages matériels réels"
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
                            property real draft: modelData.kind === "continuous" ? modelData.current : 0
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
                                        + (featureRow.modelData.code === "60" ? " · lecture seule (changement d’entrée non réversible)"
                                           : featureRow.modelData.kind === "choice" && !featureRow.modelData.choices.length ? " · options non transmises" : "")
                                      : "Annoncé · valeur non confirmée" + (featureRow.modelData.choices.length ? " · options : " + featureRow.modelData.choices.join(", ") : "")
                                color: page.colors.muted; font.pixelSize: 16; wrapMode: Text.Wrap; textFormat: Text.PlainText
                            }
                            Studio.StudioSlider {
                                Layout.fillWidth: true; Layout.minimumHeight: 44
                                visible: featureRow.modelData.kind === "continuous"
                                enabled: visible && page.canWrite("vcp", Math.round(featureRow.draft), featureRow.modelData.code)
                                from: 0; to: visible ? featureRow.modelData.maximum : 1; stepSize: 1
                                value: visible ? featureRow.draft : 0
                                onMoved: featureRow.draft = Math.round(value)
                            }
                            Studio.StudioButton {
                                Layout.fillWidth: true; Layout.minimumHeight: 44
                                visible: featureRow.modelData.kind === "continuous"
                                enabled: page.canWrite("vcp", Math.round(featureRow.draft), featureRow.modelData.code)
                                         && featureRow.draft !== featureRow.modelData.current
                                text: "Appliquer " + featureRow.draft
                                onClicked: page.setFeature(featureRow.modelData.code, Math.round(featureRow.draft))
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
                                        enabled: page.canWrite("vcp", modelData, featureRow.modelData.code)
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
                    // Preserve the 44 px action plus the two 10 px row margins.
                    Layout.minimumHeight: 64
                    implicitHeight: Math.max(64, entry.implicitHeight + 20)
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
    Design.EdgeSurface {
        id: confirmation
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        visible: page.writeState === "confirm" || ["restoring","confirming","applied","rolled_back","rollback_failed","refused","error","unchanged"].includes(page.writeState)
        height: footer.implicitHeight + 24
        color: page.colors.panel; border.color: page.colors.focus
        radius: Tokens.cardRadius
        ColumnLayout {
            id: footer
            anchors.fill: parent; anchors.margins: 12
            Text {
                Layout.fillWidth: true
                color: page.colors.text; font.pixelSize: 16; font.bold: true; wrapMode: Text.Wrap
                text: ({confirm:"Réglage réel vérifié. Confirmer sous 20 s ou retour automatique.",restoring:"Restauration en cours…",confirming:"Confirmation en cours…",applied:"Réglage confirmé.",
                        rolled_back:"Réglage précédent restauré.",rollback_failed:"Retour non vérifié : contrôler l’écran et les réglages système.",
                        refused:"Commande refusée : identité ou capacité non confirmée.",error:"Opération interrompue : vérifier l’état réel.",unchanged:"Valeur déjà appliquée."})[page.writeState] || ""
            }
            RowLayout {
                Layout.fillWidth: true
                visible: page.writeState === "confirm"
                Studio.StudioButton {
                    Layout.fillWidth: true; Layout.minimumHeight: 48
                    text: "Conserver"
                    highlighted: true
                    onClicked: if (page.decideReal) page.decideReal(true)
                }
                Studio.StudioButton {
                    Layout.fillWidth: true; Layout.minimumHeight: 48
                    text: "Annuler"
                    onClicked: if (page.decideReal) page.decideReal(false)
                }
            }
        }
    }

}

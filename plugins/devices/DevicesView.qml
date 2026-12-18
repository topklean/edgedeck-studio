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

            Text {
                Layout.fillWidth: true
                text: "Sorties disponibles"
                color: page.colors.text; font.pixelSize: 17; font.bold: true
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

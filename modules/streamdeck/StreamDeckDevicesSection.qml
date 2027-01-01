import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as StudioPalette
import "StreamDeck.js" as SD

// Embedded in DevicesView left rail as a Global-style group card.
Rectangle {
    id: section
    objectName: "devicesNavGroupStreamDeck"
    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property real zoom: 1
    property var devices: []
    property string selectedSerial: ""
    property var workerStatus: ({ available: false, missing: [], udevWarning: false, error: "" })

    signal deviceSelected(string serial)
    signal rescanRequested()
    signal addVirtualRequested(string modelId)
    signal removeVirtualRequested(string serial)
    signal removeOfflineRequested(string serial)
    signal toggleEnabledRequested(string serial, bool enabled)
    signal renameRequested(string serial, string label)

    property string newVirtualModel: "mk2"

    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallback) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params || null, fallback)
        let text = fallback !== undefined ? String(fallback) : String(key)
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    implicitHeight: sdGroupCol.implicitHeight + 16
    radius: 10
    color: section.colors.bg
    border.width: 1
    border.color: section.colors.border

    ColumnLayout {
        id: sdGroupCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            spacing: 6
            Text {
                text: section.tr("streamdeck.sectionTitle", null, "STREAM DECK").toUpperCase()
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.7
                color: section.colors.accentText
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Rectangle {
                implicitWidth: 22
                implicitHeight: 18
                radius: 9
                color: section.colors.surface
                border.width: 1
                border.color: section.colors.border
                Text {
                    anchors.centerIn: parent
                    text: String(Array.isArray(section.devices) ? section.devices.length : 0)
                    color: section.colors.muted
                    font.pixelSize: 10
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
            Studio.StudioButton {
                objectName: "sdSectionRescanBtn"
                text: section.tr("streamdeck.rescan", null, "Scanner")
                implicitHeight: 24
                font.pixelSize: 11
                onClicked: section.rescanRequested()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: section.colors.border
            opacity: 0.65
        }

    // Virtual Stream Deck quick creator
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Studio.StudioComboBox {
            id: modelCombo
            objectName: "sdVirtualModelCombo"
            Layout.fillWidth: true
            implicitHeight: 30
            popupZoom: section.zoom
            model: SD.MODEL_ORDER.map(id => {
                const m = SD.modelInfo(id)
                return m.name.replace("Stream Deck ", "") + " (" + m.cols + "×" + m.rows + ")"
            })
            currentIndex: Math.max(0, SD.MODEL_ORDER.indexOf(section.newVirtualModel))
            onActivated: idx => {
                if (idx >= 0 && idx < SD.MODEL_ORDER.length)
                    section.newVirtualModel = SD.MODEL_ORDER[idx]
            }
        }
        Studio.StudioButton {
            objectName: "sdAddVirtualBtn"
            text: section.tr("streamdeck.virtual.add", null, "+ Virtuel")
            implicitHeight: 30
            onClicked: section.addVirtualRequested(section.newVirtualModel)
        }
    }

    // Stream Deck device cards (shared StudioDeviceCard visual)
    Repeater {
        model: Array.isArray(section.devices) ? section.devices : []
        delegate: Studio.StudioDeviceCard {
            id: sdCard
            required property var modelData
            objectName: "sdDeviceCard_" + modelData.serial
            colors: section.colors
            isSelected: modelData.serial === section.selectedSerial
            isEnabled: modelData.enabled !== false
            hovered: sdCardBtn.hovered
            pressed: sdCardBtn.down
            Layout.fillWidth: true
            implicitHeight: Math.max(84, sdCardContent.implicitHeight + 22)

            // Full-card clickable button underneath interactive controls
            Button {
                id: sdCardBtn
                objectName: "chooseSd_" + sdCard.modelData.serial
                anchors.fill: parent
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                flat: true
                background: Item {}
                contentItem: Item {}
                onClicked: section.deviceSelected(sdCard.modelData.serial)
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    cursorShape: Qt.PointingHandCursor
                }
            }

            ColumnLayout {
                id: sdCardContent
                anchors.fill: parent
                anchors.margins: 11
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Studio.StudioInlineRename {
                        colors: section.colors
                        displayText: sdCard.modelData.label || sdCard.modelData.name
                        editValue: sdCard.modelData.label || ""
                        placeholderText: sdCard.modelData.name || "Stream Deck"
                        textColor: sdCard.isSelected ? section.colors.accentText : section.colors.text
                        fontPixelSize: 13
                        editButtonObjectName: "renameSdCard_" + sdCard.modelData.serial
                        editTip: section.tr("devices.renameTip", null, "Renommer")
                        saveTip: section.tr("devices.renameConfirmTip", null, "Valider le nom")
                        cancelTip: section.tr("devices.renameCancelTip", null, "Annuler")
                        onCommitted: nextLabel => section.renameRequested(sdCard.modelData.serial, nextLabel)
                    }
                    Rectangle {
                        radius: 6
                        implicitWidth: sdBadgeText.implicitWidth + 10
                        implicitHeight: 20
                        color: sdCard.modelData.virtual
                            ? section.colors.panel
                            : (sdCard.modelData.connected ? section.colors.accent : section.colors.panel)
                        border.width: 1
                        border.color: (!sdCard.modelData.virtual && sdCard.modelData.connected) ? "transparent" : section.colors.border
                        Text {
                            id: sdBadgeText
                            anchors.centerIn: parent
                            font.pixelSize: 10
                            font.bold: true
                            color: (!sdCard.modelData.virtual && sdCard.modelData.connected)
                                ? section.colors.onAccent : section.colors.muted
                            text: sdCard.modelData.virtual
                                ? section.tr("streamdeck.badge.virtual", null, "Virtuel")
                                : (sdCard.modelData.connected
                                    ? section.tr("streamdeck.badge.usb", null, "USB")
                                    : section.tr("streamdeck.badge.offline", null, "Hors ligne"))
                            textFormat: Text.PlainText
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: sdCard.modelData.cols + "×" + sdCard.modelData.rows + " · "
                            + section.tr("streamdeck.keysCount", { count: sdCard.modelData.keys }, sdCard.modelData.keys + " touches")
                        font.pixelSize: 11
                        color: section.colors.muted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioButton {
                        visible: !!sdCard.modelData.virtual || !sdCard.modelData.connected
                        objectName: sdCard.modelData.virtual ? ("removeSdVirtual_" + sdCard.modelData.serial) : ("removeSdOffline_" + sdCard.modelData.serial)
                        text: "×"
                        implicitWidth: 26
                        implicitHeight: 24
                        onClicked: {
                            if (sdCard.modelData.virtual) section.removeVirtualRequested(sdCard.modelData.serial)
                            else section.removeOfflineRequested(sdCard.modelData.serial)
                        }
                    }
                    Studio.StudioSwitch {
                        objectName: "sdEnableSwitch_" + sdCard.modelData.serial
                        Layout.fillWidth: false
                        Layout.preferredWidth: 46
                        implicitWidth: 46
                        spacing: 0
                        text: ""
                        checked: sdCard.isEnabled
                        onToggled: section.toggleEnabledRequested(sdCard.modelData.serial, checked)
                    }
                }
            }
        }
    }

    Text {
        visible: !section.devices || section.devices.length === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: 11
        color: section.colors.muted
        text: section.tr("streamdeck.emptyList", null, "Aucun Stream Deck détecté. Branche un appareil USB ou ajoute un Stream Deck virtuel ci-dessus.")
        textFormat: Text.PlainText
    }
    }
}

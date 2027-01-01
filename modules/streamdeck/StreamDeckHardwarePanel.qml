import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design" as Design
import "../../design/Tokens.js" as Tokens
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as StudioPalette

// Contextual right-hand hardware panel shown in DevicesView when a Stream Deck is selected.
ColumnLayout {
    id: panel
    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property var device: null
    property var workerStatus: ({ available: false, missing: [], udevWarning: false, error: "" })
    property string sdSubTab: "hardware"

    signal renameRequested(string serial, string label)
    signal brightnessChanged(string serial, int brightness)
    signal toggleEnabledRequested(string serial, bool enabled)
    signal configureKeysRequested(string serial)
    signal removeVirtualRequested(string serial)
    signal removeOfflineRequested(string serial)
    signal rescanRequested()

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

    spacing: 12

    // Modern contextual header (title + tags below, zero redundant subtitle)
    Design.EdgeSurface {
        Layout.fillWidth: true
        implicitHeight: sdHdrRow.implicitHeight + 28
        radius: Tokens.cardRadius
        color: panel.colors.panel
        border.color: panel.colors.border

        RowLayout {
            id: sdHdrRow
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    objectName: "selectedStreamDeckTitle"
                    Layout.fillWidth: true
                    text: panel.device ? (panel.device.label || panel.device.name) : "Stream Deck"
                    font.pixelSize: 21
                    font.bold: true
                    color: panel.colors.text
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !!panel.device
                    Rectangle {
                        radius: 6
                        implicitHeight: 22
                        implicitWidth: sdTypeTag.implicitWidth + 14
                        color: (panel.device && !panel.device.virtual && panel.device.connected) ? panel.colors.selected : panel.colors.surface
                        border.width: 1
                        border.color: (panel.device && !panel.device.virtual && panel.device.connected) ? panel.colors.accent : panel.colors.border
                        Text {
                            id: sdTypeTag
                            anchors.centerIn: parent
                            font.pixelSize: 11
                            font.bold: true
                            color: (panel.device && !panel.device.virtual && panel.device.connected) ? panel.colors.accentText : panel.colors.muted
                            text: panel.device && panel.device.virtual
                                ? panel.tr("streamdeck.badge.virtual", null, "Virtuel")
                                : (panel.device && panel.device.connected
                                    ? panel.tr("streamdeck.badge.usb", null, "USB")
                                    : panel.tr("streamdeck.badge.offline", null, "Hors ligne"))
                            textFormat: Text.PlainText
                        }
                    }
                    Rectangle {
                        radius: 6
                        implicitHeight: 22
                        implicitWidth: sdMatrixTag.implicitWidth + 14
                        color: panel.colors.surface
                        border.width: 1
                        border.color: panel.colors.border
                        Text {
                            id: sdMatrixTag
                            anchors.centerIn: parent
                            font.pixelSize: 11
                            color: panel.colors.muted
                            text: panel.device ? (panel.device.cols + "×" + panel.device.rows + " · " + panel.tr("streamdeck.keysCount", { count: panel.device.keys }, panel.device.keys + " touches")) : ""
                            textFormat: Text.PlainText
                        }
                    }
                    Rectangle {
                        radius: 6
                        implicitHeight: 22
                        implicitWidth: sdSerialTag.implicitWidth + 14
                        color: panel.colors.surface
                        border.width: 1
                        border.color: panel.colors.border
                        Text {
                            id: sdSerialTag
                            anchors.centerIn: parent
                            font.pixelSize: 11
                            color: panel.colors.muted
                            text: panel.device ? String(panel.device.serial || "") : ""
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            Studio.StudioButton {
                objectName: "sdConfigureKeysBtn"
                Layout.alignment: Qt.AlignTop
                text: panel.tr("streamdeck.configureKeys", null, "Configurer les touches →")
                enabled: !!panel.device && panel.device.enabled !== false
                onClicked: if (panel.device) panel.configureKeysRequested(panel.device.serial)
            }
        }
    }

    // Disabled Stream Deck banner
    Rectangle {
        objectName: "sdDisabledBanner"
        Layout.fillWidth: true
        visible: !!panel.device && panel.device.enabled === false
        implicitHeight: sdDisRow.implicitHeight + 16
        radius: 10
        color: panel.colors.panel
        border.width: 1
        border.color: panel.colors.border

        RowLayout {
            id: sdDisRow
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10
            Text {
                Layout.fillWidth: true
                text: panel.tr("streamdeck.disabledBanner", null, "Stream Deck désactivé dans ce profil — touches éteintes, commandes ignorées et masqué des Pages.")
                color: panel.colors.muted
                font.pixelSize: 12
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
            Studio.StudioButton {
                objectName: "sdReenableBtn"
                text: panel.tr("devices.reenableBtn", null, "Réactiver")
                highlighted: true
                onClicked: if (panel.device) panel.toggleEnabledRequested(panel.device.serial, true)
            }
        }
    }

    // Modern segmented sub-tabs bar for Stream Deck details
    Rectangle {
        objectName: "sdSubTabsBar"
        Layout.fillWidth: true
        implicitHeight: sdTabsRow.implicitHeight + 10
        radius: 10
        color: panel.colors.bg
        border.width: 1
        border.color: panel.colors.border

        RowLayout {
            id: sdTabsRow
            anchors.fill: parent
            anchors.margins: 5
            spacing: 6

            Repeater {
                model: [
                    { key: "hardware", label: panel.tr("streamdeck.tab.hardware", null, "Matériel & Profil") },
                    { key: "diagnostic", label: panel.tr("streamdeck.tab.diagnostic", null, "Diagnostic") }
                ]
                delegate: Studio.StudioSegmentedTab {
                    required property var modelData
                    objectName: "sdSubTab_" + modelData.key
                    colors: panel.colors
                    text: modelData.label
                    active: panel.sdSubTab === modelData.key
                    onClicked: panel.sdSubTab = modelData.key
                }
            }
            Item { Layout.fillWidth: true }
        }
    }

    // Hardware settings card
    Design.EdgeSurface {
        Layout.fillWidth: true
        visible: panel.sdSubTab === "hardware"
        implicitHeight: settingsCol.implicitHeight + 24
        radius: Tokens.cardRadius
        color: panel.colors.panel
        border.color: panel.colors.border

        ColumnLayout {
            id: settingsCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            Text {
                text: panel.tr("streamdeck.hardware.title", null, "Réglages matériel")
                font.pixelSize: 14
                font.bold: true
                color: panel.colors.text
                textFormat: Text.PlainText
            }

            // Custom name
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    text: panel.tr("streamdeck.hardware.name", null, "Nom d'affichage")
                    font.pixelSize: 13
                    color: panel.colors.muted
                    Layout.preferredWidth: 160
                    textFormat: Text.PlainText
                }
                TextField {
                    id: nameField
                    objectName: "sdHardwareNameInput"
                    Layout.fillWidth: true
                    Layout.maximumWidth: 420
                    implicitHeight: 34
                    font.pixelSize: 13
                    color: panel.colors.text
                    placeholderTextColor: panel.colors.muted
                    placeholderText: panel.device ? panel.device.name : "Stream Deck"
                    text: panel.device ? (panel.device.label || "") : ""
                    maximumLength: 48
                    background: Studio.StudioControlBackground {
                        owner: parent
                        ink: panel.colors
                        down: false
                        focused: parent.activeFocus
                        radius: 8
                    }
                    onEditingFinished: {
                        if (panel.device) panel.renameRequested(panel.device.serial, text.trim())
                    }
                }
            }

            // Active in Pages & widgets
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: panel.tr("streamdeck.hardware.enabled", null, "Actif dans Pages et widgets")
                        font.pixelSize: 13
                        color: panel.colors.text
                        textFormat: Text.PlainText
                    }
                    Text {
                        text: panel.tr("streamdeck.hardware.enabledHint", null, "Affiche cet appareil dans le sélecteur d'appareils pour configurer ses touches.")
                        font.pixelSize: 11
                        color: panel.colors.muted
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                }
                Studio.StudioSwitch {
                    checked: !!(panel.device && panel.device.enabled !== false)
                    onToggled: if (panel.device) panel.toggleEnabledRequested(panel.device.serial, checked)
                }
            }

            // Brightness
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    text: panel.tr("streamdeck.brightness", null, "Luminosité") + " (" + (panel.device ? panel.device.brightness : 75) + "%)"
                    font.pixelSize: 13
                    color: panel.colors.text
                    Layout.preferredWidth: 160
                    textFormat: Text.PlainText
                }
                Studio.StudioSlider {
                    id: brightnessSlider
                    objectName: "sdHardwareBrightnessSlider"
                    Layout.fillWidth: true
                    Layout.maximumWidth: 420
                    from: 0
                    to: 100
                    stepSize: 5
                    enabled: !!panel.device && panel.device.enabled !== false
                    onMoved: if (panel.device) panel.brightnessChanged(panel.device.serial, Math.round(value))
                }
                Binding {
                    target: brightnessSlider
                    property: "value"
                    value: panel.device ? panel.device.brightness : 75
                    when: !brightnessSlider.pressed
                }
            }

            // Virtual or offline delete row
            RowLayout {
                visible: !!(panel.device && (panel.device.virtual || !panel.device.connected))
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Studio.StudioButton {
                    objectName: "sdRemoveDeviceBtn"
                    text: panel.device && panel.device.virtual
                        ? panel.tr("streamdeck.virtual.remove", null, "Supprimer cet appareil virtuel")
                        : panel.tr("streamdeck.offline.remove", null, "Oublier cet appareil hors ligne")
                    onClicked: {
                        if (!panel.device) return
                        if (panel.device.virtual) panel.removeVirtualRequested(panel.device.serial)
                        else panel.removeOfflineRequested(panel.device.serial)
                    }
                }
            }
        }
    }

    // Diagnostic / USB & udev status
    Design.EdgeSurface {
        id: diagSurface
        Layout.fillWidth: true
        visible: panel.sdSubTab === "diagnostic"
        readonly property bool hasMissing: panel.workerStatus && Array.isArray(panel.workerStatus.missing) && panel.workerStatus.missing.length > 0
        readonly property bool hasUdev: !!(panel.workerStatus && panel.workerStatus.udevWarning)
        implicitHeight: diagCol.implicitHeight + 24
        radius: Tokens.cardRadius
        color: (hasMissing || hasUdev) ? "#2b2214" : panel.colors.panel
        border.color: (hasMissing || hasUdev) ? "#d97706" : panel.colors.border

        ColumnLayout {
            id: diagCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    font.pixelSize: 13
                    font.bold: true
                    color: (diagSurface.hasMissing || diagSurface.hasUdev) ? "#fbbf24" : panel.colors.text
                    text: diagSurface.hasUdev
                        ? panel.tr("streamdeck.diag.udevTitle", null, "Droits USB (udev) requis")
                        : (diagSurface.hasMissing
                            ? panel.tr("streamdeck.diag.depsTitle", null, "Dépendances USB absentes")
                            : panel.tr("streamdeck.diag.readyTitle", null, "Pont HID prêt"))
                    textFormat: Text.PlainText
                }
                Studio.StudioButton {
                    text: panel.tr("streamdeck.rescan", null, "Scanner")
                    implicitHeight: 28
                    onClicked: panel.rescanRequested()
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.pixelSize: 12
                color: (diagSurface.hasMissing || diagSurface.hasUdev) ? "#fde68a" : panel.colors.muted
                text: diagSurface.hasUdev
                    ? panel.tr("streamdeck.diag.udevHint", null, "Ajoute /etc/udev/rules.d/50-elgato.rules (VID 0x0fd9, TAG+=\"uaccess\") puis rebranche l'appareil.")
                    : (diagSurface.hasMissing
                        ? panel.tr("streamdeck.diag.depsHint", { deps: panel.workerStatus.missing.join(", ") },
                            "Manquant : " + panel.workerStatus.missing.join(", ") + ". Le mode virtuel reste actif. Voir docs/STREAM_DECK.md.")
                        : panel.tr("streamdeck.diag.readyHint", null, "Les appareils USB Elgato et les decks virtuels sont opérationnels."))
                textFormat: Text.PlainText
            }
        }
    }

    Item { Layout.fillHeight: true }
}

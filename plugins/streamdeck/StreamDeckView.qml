import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as StudioPalette
import "StreamDeck.js" as SD

FocusScope {
    id: root
    property var studioContext: ({})
    readonly property var colors: studioContext && studioContext.colors ? studioContext.colors : StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    readonly property var i18n: studioContext && studioContext.i18n ? studioContext.i18n : null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    readonly property real zoom: studioContext && Number.isFinite(studioContext.zoom) ? studioContext.zoom : 1
    readonly property bool tabActive: studioContext ? studioContext.active !== false : true

    function tr(key, params, fallback) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params || null, fallback)
        let text = fallback !== undefined ? String(fallback) : String(key)
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    // Bindable properties (driven by StudioPage.qml or overridden in offscreen tests)
    property var devices: []
    property var config: SD.defaultConfig()
    property int configRevision: 0
    property int liveRevision: 0
    property var workerStatus: ({ available: false, missing: [], udevWarning: false, error: "", venvPath: "" })
    property var liveStateProvider: null
    property var obsScenesList: []
    property var obsSceneSourcesProvider: null
    property var obsSourceFiltersProvider: null
    property var obsMacrosList: []
    property var audioNodesList: []
    property var deckPagesList: []

    property var rescanReal: null
    property var addVirtualReal: null
    property var removeVirtualReal: null
    property var setDeviceLabelReal: null
    property var setDeviceBrightnessReal: null
    property var setDevicePageReal: null
    property var addPageReal: null
    property var removePageReal: null
    property var renamePageReal: null
    property var setKeyReal: null
    property var clearKeyReal: null
    property var triggerKeyReal: null

    property string selectedSerial: ""
    property int selectedKeyIndex: 0
    property string newVirtualModel: "mk2"

    readonly property var activeDevice: {
        void configRevision
        const list = Array.isArray(devices) ? devices : []
        if (list.length === 0) return null
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].serial === selectedSerial) return list[i]
        }
        return list[0]
    }
    readonly property string effectiveSerial: activeDevice ? activeDevice.serial : ""
    readonly property var activeDeviceCfg: {
        void configRevision
        if (!effectiveSerial || !config || !config.devices) return null
        return config.devices[effectiveSerial] || null
    }
    readonly property var activePageObj: {
        void configRevision
        return activeDeviceCfg ? SD.getDevicePage(activeDeviceCfg, activeDeviceCfg.activePageId) : null
    }
    readonly property var activeKeyCfg: {
        void configRevision
        if (!activeDeviceCfg || !activePageObj) return SD.defaultKey()
        return SD.getKeyConfig(activeDeviceCfg, activePageObj.id, selectedKeyIndex)
    }
    readonly property var currentLiveState: {
        void liveRevision
        void configRevision
        if (typeof liveStateProvider === "function" && effectiveSerial)
            return liveStateProvider(effectiveSerial)
        return ({})
    }

    onEffectiveSerialChanged: {
        if (effectiveSerial !== selectedSerial) selectedSerial = effectiveSerial
        if (activeDevice && selectedKeyIndex >= activeDevice.keys) selectedKeyIndex = 0
    }

    function updateSelectedKey(patch) {
        if (!effectiveSerial || !activePageObj || typeof setKeyReal !== "function") return
        const merged = Object.assign({}, activeKeyCfg, patch)
        if (patch.params !== undefined) merged.params = Object.assign({}, activeKeyCfg.params || {}, patch.params)
        setKeyReal(effectiveSerial, activePageObj.id, selectedKeyIndex, merged)
    }

    function actionLabel(item) {
        return tr(item.labelKey, null, item.fallback)
    }

    function iconUrlFor(relPath) {
        if (!relPath) return ""
        if (relPath.indexOf("://") >= 0) return relPath
        return Qt.resolvedUrl("../../" + relPath)
    }

    readonly property var colorSwatches: [
        "", "#181b29", "#1f2937", "#251c45", "#3d1620", "#133022", "#332611", "#162d47"
    ]
    readonly property var accentSwatches: [
        "", "#8552f5", "#e5484d", "#30a46c", "#3b82f6", "#f59e0b", "#ec4899", "#06b6d4"
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 12

        // =====================================================================
        // LEFT COLUMN — Devices list + Virtual creator + Diagnostic status
        // =====================================================================
        Rectangle {
            id: leftRail
            Layout.preferredWidth: 292
            Layout.minimumWidth: 260
            Layout.maximumWidth: 340
            Layout.fillHeight: true
            radius: 12
            color: root.colors.panel
            border.width: 1
            border.color: root.colors.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: root.tr("streamdeck.title", null, "Stream Deck")
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        color: root.colors.text
                        Layout.fillWidth: true
                    }
                    Studio.StudioButton {
                        objectName: "sdRescanBtn"
                        text: root.tr("streamdeck.rescan", null, "Scanner")
                        implicitHeight: 32
                        onClicked: if (typeof root.rescanReal === "function") root.rescanReal()
                    }
                }

                // Virtual device quick creator
                Rectangle {
                    Layout.fillWidth: true
                    radius: 8
                    color: root.colors.surface
                    border.width: 1
                    border.color: root.colors.border
                    implicitHeight: virtualCreatorCol.implicitHeight + 16

                    ColumnLayout {
                        id: virtualCreatorCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6
                        Text {
                            text: root.tr("streamdeck.virtual.title", null, "Mode aperçu virtuel")
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: root.colors.muted
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Studio.StudioComboBox {
                                id: virtualModelCombo
                                objectName: "sdVirtualModelCombo"
                                Layout.fillWidth: true
                                implicitHeight: 32
                                popupZoom: root.zoom
                                model: SD.MODEL_ORDER.map(id => {
                                    const m = SD.modelInfo(id)
                                    return m.name.replace("Stream Deck ", "") + " (" + m.cols + "×" + m.rows + ")"
                                })
                                currentIndex: Math.max(0, SD.MODEL_ORDER.indexOf(root.newVirtualModel))
                                onActivated: idx => {
                                    if (idx >= 0 && idx < SD.MODEL_ORDER.length)
                                        root.newVirtualModel = SD.MODEL_ORDER[idx]
                                }
                            }
                            Studio.StudioButton {
                                objectName: "sdAddVirtualBtn"
                                text: root.tr("streamdeck.virtual.add", null, "+ Virtuel")
                                implicitHeight: 32
                                onClicked: {
                                    if (typeof root.addVirtualReal === "function") {
                                        const serial = root.addVirtualReal(root.newVirtualModel, "")
                                        if (serial) root.selectedSerial = serial
                                    }
                                }
                            }
                        }
                    }
                }

                // Device list
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: Array.isArray(root.devices) ? root.devices : []
                            delegate: Rectangle {
                                id: devCard
                                required property var modelData
                                objectName: "sdDeviceCard_" + modelData.serial
                                Layout.fillWidth: true
                                implicitHeight: devCardCol.implicitHeight + 18
                                radius: 10
                                readonly property bool isSelected: modelData.serial === root.effectiveSerial
                                color: isSelected ? root.colors.selected : (cardMouse.containsMouse ? root.colors.hover : root.colors.surface)
                                border.width: isSelected ? 2 : 1
                                border.color: isSelected ? root.colors.accent : root.colors.border

                                MouseArea {
                                    id: cardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedSerial = devCard.modelData.serial
                                        root.selectedKeyIndex = 0
                                    }
                                }

                                ColumnLayout {
                                    id: devCardCol
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            text: devCard.modelData.label || devCard.modelData.name
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: root.colors.text
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Rectangle {
                                            radius: 6
                                            implicitWidth: badgeTxt.implicitWidth + 10
                                            implicitHeight: 20
                                            color: devCard.modelData.virtual
                                                ? root.colors.surface
                                                : (devCard.modelData.connected ? root.colors.accent : root.colors.surface)
                                            border.width: 1
                                            border.color: devCard.modelData.virtual ? root.colors.border : "transparent"
                                            Text {
                                                id: badgeTxt
                                                anchors.centerIn: parent
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                                color: (!devCard.modelData.virtual && devCard.modelData.connected)
                                                    ? root.colors.onAccent : root.colors.muted
                                                text: devCard.modelData.virtual
                                                    ? root.tr("streamdeck.badge.virtual", null, "Virtuel")
                                                    : (devCard.modelData.connected
                                                        ? root.tr("streamdeck.badge.usb", null, "USB")
                                                        : root.tr("streamdeck.badge.offline", null, "Hors ligne"))
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            text: devCard.modelData.cols + "×" + devCard.modelData.rows + " · "
                                                + root.tr("streamdeck.keysCount", { count: devCard.modelData.keys }, devCard.modelData.keys + " touches")
                                            font.pixelSize: 12
                                            color: root.colors.muted
                                            Layout.fillWidth: true
                                        }
                                        Studio.StudioButton {
                                            visible: !!devCard.modelData.virtual
                                            text: "×"
                                            implicitWidth: 26
                                            implicitHeight: 24
                                            onClicked: {
                                                if (typeof root.removeVirtualReal === "function")
                                                    root.removeVirtualReal(devCard.modelData.serial)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: !root.devices || root.devices.length === 0
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.pixelSize: 12
                            color: root.colors.muted
                            text: root.tr("streamdeck.emptyList", null, "Aucun Stream Deck détecté. Branche un appareil USB ou ajoute un Stream Deck virtuel ci-dessus.")
                        }
                    }
                }

                // Diagnostic / Dependencies / udev footer
                Rectangle {
                    id: diagCard
                    Layout.fillWidth: true
                    radius: 8
                    readonly property bool hasMissing: root.workerStatus && Array.isArray(root.workerStatus.missing) && root.workerStatus.missing.length > 0
                    readonly property bool hasUdev: !!(root.workerStatus && root.workerStatus.udevWarning)
                    color: (hasMissing || hasUdev) ? "#2b2214" : root.colors.surface
                    border.width: 1
                    border.color: (hasMissing || hasUdev) ? "#d97706" : root.colors.border
                    implicitHeight: diagCol.implicitHeight + 16

                    ColumnLayout {
                        id: diagCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4
                        Text {
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: (diagCard.hasMissing || diagCard.hasUdev) ? "#fbbf24" : root.colors.text
                            text: diagCard.hasUdev
                                ? root.tr("streamdeck.diag.udevTitle", null, "Droits USB (udev) requis")
                                : (diagCard.hasMissing
                                    ? root.tr("streamdeck.diag.depsTitle", null, "Dépendances USB absentes")
                                    : root.tr("streamdeck.diag.readyTitle", null, "Pont HID prêt"))
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.pixelSize: 11
                            color: (diagCard.hasMissing || diagCard.hasUdev) ? "#fde68a" : root.colors.muted
                            text: diagCard.hasUdev
                                ? root.tr("streamdeck.diag.udevHint", null, "Ajoute la règle /etc/udev/rules.d/50-elgato.rules (VID 0x0fd9, TAG+=\"uaccess\") puis rebranche l'appareil.")
                                : (diagCard.hasMissing
                                    ? root.tr("streamdeck.diag.depsHint", { deps: root.workerStatus.missing.join(", ") },
                                        "Manquant : " + root.workerStatus.missing.join(", ") + ". Le mode virtuel reste actif. Voir docs/STREAM_DECK.md.")
                                    : root.tr("streamdeck.diag.readyHint", null, "Les appareils USB Elgato et les decks virtuels sont opérationnels."))
                        }
                    }
                }
            }
        }

        // =====================================================================
        // CENTER COLUMN — Device bar + Pages + Interactive Stream Deck Grid
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: root.colors.panel
            border.width: 1
            border.color: root.colors.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Empty state when no device
                Item {
                    visible: !root.activeDevice
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 12
                        width: Math.min(parent.width - 32, 460)

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.tr("streamdeck.emptyCenter.title", null, "Configurer un Elgato Stream Deck")
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            color: root.colors.text
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            font.pixelSize: 13
                            color: root.colors.muted
                            text: root.tr("streamdeck.emptyCenter.body", null, "Branche un Stream Deck Mini, MK.2, XL ou Neo, ou crée un appareil virtuel pour concevoir et tester tes touches directement dans Studio.")
                        }
                        Flow {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 8
                            Repeater {
                                model: SD.MODEL_ORDER
                                delegate: Studio.StudioButton {
                                    required property string modelData
                                    readonly property var mInfo: SD.modelInfo(modelData)
                                    text: "+ " + mInfo.name.replace("Stream Deck ", "") + " (" + mInfo.cols + "×" + mInfo.rows + ")"
                                    onClicked: {
                                        if (typeof root.addVirtualReal === "function") {
                                            const serial = root.addVirtualReal(modelData, "")
                                            if (serial) root.selectedSerial = serial
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Active device header & controls
                RowLayout {
                    visible: !!root.activeDevice
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: root.activeDevice ? (root.activeDevice.label || root.activeDevice.name) : ""
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        color: root.colors.text
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.tr("streamdeck.brightness", null, "Luminosité") + " " + (root.activeDeviceCfg ? root.activeDeviceCfg.brightness : 75) + "%"
                        font.pixelSize: 12
                        color: root.colors.muted
                    }
                    Studio.StudioSlider {
                        id: brightnessSlider
                        objectName: "sdBrightnessSlider"
                        Layout.preferredWidth: 130
                        from: 0
                        to: 100
                        stepSize: 5
                        value: root.activeDeviceCfg ? root.activeDeviceCfg.brightness : 75
                        onMoved: {
                            if (root.effectiveSerial && typeof root.setDeviceBrightnessReal === "function")
                                root.setDeviceBrightnessReal(root.effectiveSerial, Math.round(value))
                        }
                    }
                }

                // Internal Stream Deck pages bar
                RowLayout {
                    visible: !!root.activeDevice && !!root.activeDeviceCfg
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: root.tr("streamdeck.pages.label", null, "Pages :")
                        font.pixelSize: 12
                        color: root.colors.muted
                    }

                    Repeater {
                        model: root.activeDeviceCfg && Array.isArray(root.activeDeviceCfg.pages) ? root.activeDeviceCfg.pages : []
                        delegate: Studio.StudioButton {
                            required property var modelData
                            readonly property bool isCurrent: root.activePageObj && modelData.id === root.activePageObj.id
                            text: modelData.name
                            implicitHeight: 30
                            checked: isCurrent
                            checkable: true
                            onClicked: {
                                if (root.effectiveSerial && typeof root.setDevicePageReal === "function")
                                    root.setDevicePageReal(root.effectiveSerial, modelData.id)
                            }
                        }
                    }

                    Studio.StudioButton {
                        objectName: "sdAddPageBtn"
                        text: "+ " + root.tr("streamdeck.pages.add", null, "Page")
                        implicitHeight: 30
                        onClicked: {
                            if (root.effectiveSerial && typeof root.addPageReal === "function")
                                root.addPageReal(root.effectiveSerial, "")
                        }
                    }

                    Studio.StudioButton {
                        objectName: "sdRemovePageBtn"
                        visible: !!(root.activeDeviceCfg && root.activeDeviceCfg.pages && root.activeDeviceCfg.pages.length > 1)
                        text: root.tr("streamdeck.pages.remove", null, "Suppr.")
                        implicitHeight: 30
                        onClicked: {
                            if (root.effectiveSerial && root.activePageObj && typeof root.removePageReal === "function")
                                root.removePageReal(root.effectiveSerial, root.activePageObj.id)
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // Hardware bezel & interactive LCD key grid
                Item {
                    visible: !!root.activeDevice
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property int cols: root.activeDevice ? root.activeDevice.cols : 5
                    readonly property int rows: root.activeDevice ? root.activeDevice.rows : 3
                    readonly property int spacingPx: cols >= 8 ? 8 : 12
                    readonly property int padPx: 20
                    readonly property int tilePx: {
                        const availW = Math.max(120, width - padPx * 2 - spacingPx * (cols - 1))
                        const availH = Math.max(120, height - padPx * 2 - spacingPx * (rows - 1))
                        return Math.max(52, Math.min(104, Math.floor(Math.min(availW / cols, availH / rows))))
                    }

                    Rectangle {
                        id: hardwareBezel
                        anchors.centerIn: parent
                        width: parent.cols * parent.tilePx + (parent.cols - 1) * parent.spacingPx + parent.padPx * 2
                        height: parent.rows * parent.tilePx + (parent.rows - 1) * parent.spacingPx + parent.padPx * 2
                        radius: 18
                        color: "#0b0d14"
                        border.width: 2
                        border.color: root.colors.border

                        Grid {
                            id: keyGrid
                            anchors.centerIn: parent
                            columns: hardwareBezel.parent.cols
                            rows: hardwareBezel.parent.rows
                            spacing: hardwareBezel.parent.spacingPx

                            Repeater {
                                model: root.activeDevice ? root.activeDevice.keys : 0
                                delegate: Rectangle {
                                    id: keyTile
                                    required property int index
                                    objectName: "sdKeyTile_" + index
                                    width: hardwareBezel.parent.tilePx
                                    height: hardwareBezel.parent.tilePx
                                    radius: 10
                                    clip: true

                                    readonly property var kCfg: {
                                        void root.configRevision
                                        return (root.activeDeviceCfg && root.activePageObj)
                                            ? SD.getKeyConfig(root.activeDeviceCfg, root.activePageObj.id, index)
                                            : SD.defaultKey()
                                    }
                                    readonly property var vis: SD.resolveKeyVisual(kCfg, root.currentLiveState, root.colors, root.i18n)
                                    readonly property bool isSelected: index === root.selectedKeyIndex

                                    color: vis.bg
                                    border.width: isSelected ? 2 : (vis.active ? 2 : 1)
                                    border.color: isSelected ? root.colors.accent : (vis.active ? vis.accent : "#2a3045")

                                    // Top accent indicator strip
                                    Rectangle {
                                        visible: keyTile.vis.actionType !== "none"
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 3
                                        color: keyTile.vis.accent
                                    }

                                    // Slot number corner hint
                                    Text {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.topMargin: 5
                                        anchors.leftMargin: 6
                                        text: String(keyTile.index + 1)
                                        font.pixelSize: 10
                                        color: "#8892b0"
                                    }

                                    // Live state badge (PGM / PRV / MUTE / ON / PLAY)
                                    Rectangle {
                                        visible: !!keyTile.vis.badge
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 5
                                        anchors.rightMargin: 5
                                        radius: 4
                                        implicitWidth: tileBadgeTxt.implicitWidth + 6
                                        implicitHeight: 15
                                        color: keyTile.vis.accent
                                        Text {
                                            id: tileBadgeTxt
                                            anchors.centerIn: parent
                                            text: keyTile.vis.badge
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            color: "#ffffff"
                                        }
                                    }

                                    // Tinted icon
                                    Item {
                                        visible: !!keyTile.vis.iconPath
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.verticalCenterOffset: keyTile.vis.label ? -8 : 0
                                        width: Math.max(20, Math.round(keyTile.width * 0.36))
                                        height: width
                                        Image {
                                            id: tileIconImg
                                            anchors.fill: parent
                                            source: root.iconUrlFor(keyTile.vis.iconPath)
                                            sourceSize: Qt.size(width * 2, height * 2)
                                            fillMode: Image.PreserveAspectFit
                                            visible: false
                                        }
                                        MultiEffect {
                                            anchors.fill: tileIconImg
                                            source: tileIconImg
                                            colorization: 1.0
                                            colorizationColor: keyTile.vis.fg
                                        }
                                    }

                                    // Key label
                                    Text {
                                        visible: !!keyTile.vis.label
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        font.pixelSize: keyTile.width >= 80 ? 11 : 10
                                        font.weight: Font.Medium
                                        color: keyTile.vis.fg
                                        text: keyTile.vis.label
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedKeyIndex = keyTile.index
                                        onDoubleClicked: {
                                            root.selectedKeyIndex = keyTile.index
                                            if (root.effectiveSerial && typeof root.triggerKeyReal === "function")
                                                root.triggerKeyReal(root.effectiveSerial, keyTile.index)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom hint
                Text {
                    visible: !!root.activeDevice
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 12
                    color: root.colors.muted
                    text: root.tr("streamdeck.gridHint", null, "Clic : sélectionner une touche · Double-clic ou « Tester l'appui » : exécuter l'action en direct.")
                }
            }
        }

        // =====================================================================
        // RIGHT COLUMN — Selected Key Inspector
        // =====================================================================
        Rectangle {
            Layout.preferredWidth: 324
            Layout.minimumWidth: 280
            Layout.maximumWidth: 370
            Layout.fillHeight: true
            radius: 12
            color: root.colors.panel
            border.width: 1
            border.color: root.colors.border

            ScrollView {
                anchors.fill: parent
                anchors.margins: 12
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    width: parent.width
                    spacing: 12
                    visible: !!root.activeDevice && !!root.activeDeviceCfg

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.tr("streamdeck.inspector.title", { index: root.selectedKeyIndex + 1 }, "Touche #" + (root.selectedKeyIndex + 1))
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: root.colors.text
                            Layout.fillWidth: true
                        }
                        Studio.StudioButton {
                            objectName: "sdTestKeyBtn"
                            text: root.tr("streamdeck.inspector.test", null, "Tester l'appui")
                            implicitHeight: 30
                            enabled: root.activeKeyCfg.actionType !== "none"
                            onClicked: {
                                if (root.effectiveSerial && typeof root.triggerKeyReal === "function")
                                    root.triggerKeyReal(root.effectiveSerial, root.selectedKeyIndex)
                            }
                        }
                    }

                    // Action selector
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.inspector.action", null, "Action")
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            id: actionCombo
                            objectName: "sdActionCombo"
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: SD.ACTION_TYPES.map(a => root.actionLabel(a))
                            currentIndex: {
                                const idx = SD.ACTION_TYPES.findIndex(a => a.id === root.activeKeyCfg.actionType)
                                return idx >= 0 ? idx : 0
                            }
                            onActivated: idx => {
                                if (idx >= 0 && idx < SD.ACTION_TYPES.length)
                                    root.updateSelectedKey({ actionType: SD.ACTION_TYPES[idx].id })
                            }
                        }
                    }

                    // --- Context parameters ---
                    // OBS Scene (for obs_scene & obs_source_toggle)
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "obs_scene" || root.activeKeyCfg.actionType === "obs_source_toggle"
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.param.obsScene", null, "Scène OBS")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: Array.isArray(root.obsScenesList) && root.obsScenesList.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: root.obsScenesList
                            currentIndex: Math.max(0, root.obsScenesList.indexOf(String(root.activeKeyCfg.params.sceneName || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < root.obsScenesList.length)
                                    root.updateSelectedKey({ params: { sceneName: root.obsScenesList[idx] } })
                            }
                        }
                        TextField {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            font.pixelSize: 13
                            color: root.colors.text
                            placeholderTextColor: root.colors.muted
                            placeholderText: root.tr("streamdeck.param.scenePlaceholder", null, "Nom exact de la scène OBS…")
                            text: String(root.activeKeyCfg.params.sceneName || "")
                            background: Studio.StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 8 }
                            onEditingFinished: root.updateSelectedKey({ params: { sceneName: text.trim() } })
                        }
                    }

                    // OBS Source (for obs_source_toggle & obs_filter_toggle)
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "obs_source_toggle" || root.activeKeyCfg.actionType === "obs_filter_toggle"
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property var sourcesForScene: {
                            const s = String(root.activeKeyCfg.params.sceneName || "")
                            return (typeof root.obsSceneSourcesProvider === "function" && s) ? root.obsSceneSourcesProvider(s) : []
                        }
                        Text {
                            text: root.tr("streamdeck.param.obsSource", null, "Source OBS")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: parent.sourcesForScene.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: parent.sourcesForScene
                            currentIndex: Math.max(0, parent.sourcesForScene.indexOf(String(root.activeKeyCfg.params.sourceName || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < parent.sourcesForScene.length)
                                    root.updateSelectedKey({ params: { sourceName: parent.sourcesForScene[idx] } })
                            }
                        }
                        TextField {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            font.pixelSize: 13
                            color: root.colors.text
                            placeholderTextColor: root.colors.muted
                            placeholderText: root.tr("streamdeck.param.sourcePlaceholder", null, "Nom de la source OBS…")
                            text: String(root.activeKeyCfg.params.sourceName || "")
                            background: Studio.StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 8 }
                            onEditingFinished: root.updateSelectedKey({ params: { sourceName: text.trim() } })
                        }
                    }

                    // OBS Filter
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "obs_filter_toggle"
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property var filtersForSource: {
                            const s = String(root.activeKeyCfg.params.sourceName || "")
                            return (typeof root.obsSourceFiltersProvider === "function" && s) ? root.obsSourceFiltersProvider(s) : []
                        }
                        Text {
                            text: root.tr("streamdeck.param.obsFilter", null, "Filtre OBS")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: parent.filtersForSource.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: parent.filtersForSource
                            currentIndex: Math.max(0, parent.filtersForSource.indexOf(String(root.activeKeyCfg.params.filterName || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < parent.filtersForSource.length)
                                    root.updateSelectedKey({ params: { filterName: parent.filtersForSource[idx] } })
                            }
                        }
                        TextField {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            font.pixelSize: 13
                            color: root.colors.text
                            placeholderTextColor: root.colors.muted
                            placeholderText: root.tr("streamdeck.param.filterPlaceholder", null, "Nom du filtre OBS…")
                            text: String(root.activeKeyCfg.params.filterName || "")
                            background: Studio.StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 8 }
                            onEditingFinished: root.updateSelectedKey({ params: { filterName: text.trim() } })
                        }
                    }

                    // OBS Macro selector
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "obs_macro"
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.param.obsMacro", null, "Macro OBS (widget existant)")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: Array.isArray(root.obsMacrosList) && root.obsMacrosList.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: root.obsMacrosList.map(m => m.title)
                            currentIndex: Math.max(0, root.obsMacrosList.findIndex(m => m.wid === String(root.activeKeyCfg.params.macroWid || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < root.obsMacrosList.length)
                                    root.updateSelectedKey({ params: { macroWid: root.obsMacrosList[idx].wid, macroName: root.obsMacrosList[idx].title } })
                            }
                        }
                        Text {
                            visible: !Array.isArray(root.obsMacrosList) || root.obsMacrosList.length === 0
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font.pixelSize: 12
                            color: root.colors.muted
                            text: root.tr("streamdeck.param.noMacros", null, "Crée un widget Macro OBS dans Pages et widgets pour le sélectionner ici.")
                        }
                    }

                    // Audio Mute selector
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "audio_mute"
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.param.audioNode", null, "Périphérique / Source PipeWire")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: Array.isArray(root.audioNodesList) && root.audioNodesList.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: root.audioNodesList.map(n => n.label)
                            currentIndex: Math.max(0, root.audioNodesList.findIndex(n => n.key === String(root.activeKeyCfg.params.nodeKey || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < root.audioNodesList.length)
                                    root.updateSelectedKey({ params: { nodeKey: root.audioNodesList[idx].key, nodeLabel: root.audioNodesList[idx].label } })
                            }
                        }
                    }

                    // Deck Page selector
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "deck_page"
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.param.deckPage", null, "Page EdgeDeck cible")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: Array.isArray(root.deckPagesList) && root.deckPagesList.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: root.deckPagesList.map(p => p.name)
                            currentIndex: Math.max(0, root.deckPagesList.findIndex(p => p.pid === String(root.activeKeyCfg.params.pageId || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < root.deckPagesList.length)
                                    root.updateSelectedKey({ params: { pageId: root.deckPagesList[idx].pid, pageName: root.deckPagesList[idx].name } })
                            }
                        }
                    }

                    // Stream Deck internal page selector
                    ColumnLayout {
                        visible: root.activeKeyCfg.actionType === "sd_page"
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property var sdPages: root.activeDeviceCfg && Array.isArray(root.activeDeviceCfg.pages) ? root.activeDeviceCfg.pages : []
                        Text {
                            text: root.tr("streamdeck.param.sdPage", null, "Page interne Stream Deck")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            visible: parent.sdPages.length > 0
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: parent.sdPages.map(p => p.name)
                            currentIndex: Math.max(0, parent.sdPages.findIndex(p => p.id === String(root.activeKeyCfg.params.targetPageId || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < parent.sdPages.length)
                                    root.updateSelectedKey({ params: { targetPageId: parent.sdPages[idx].id, targetPageName: parent.sdPages[idx].name } })
                            }
                        }
                    }

                    // Separator
                    Rectangle { Layout.fillWidth: true; height: 1; color: root.colors.border }

                    // Appearance: Label + Icon + Colors
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.inspector.label", null, "Libellé personnalisé")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        TextField {
                            objectName: "sdKeyLabelInput"
                            Layout.fillWidth: true
                            implicitHeight: 34
                            font.pixelSize: 13
                            color: root.colors.text
                            placeholderTextColor: root.colors.muted
                            placeholderText: root.tr("streamdeck.inspector.labelPlaceholder", null, "Automatique si vide…")
                            text: root.activeKeyCfg.label || ""
                            background: Studio.StudioControlBackground { owner: parent; ink: root.colors; down: false; focused: parent.activeFocus; radius: 8 }
                            onEditingFinished: root.updateSelectedKey({ label: text.trim() })
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.inspector.icon", null, "Icône")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        Studio.StudioComboBox {
                            Layout.fillWidth: true
                            popupZoom: root.zoom
                            model: SD.ICON_PRESETS.map(p => p.label)
                            currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (root.activeKeyCfg.iconPath || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < SD.ICON_PRESETS.length)
                                    root.updateSelectedKey({ iconPath: SD.ICON_PRESETS[idx].path })
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.inspector.bgColor", null, "Couleur de fond")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        RowLayout {
                            spacing: 6
                            Repeater {
                                model: root.colorSwatches
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 24; height: 24; radius: 6
                                    color: modelData || root.colors.surface
                                    border.width: (root.activeKeyCfg.bgColor || "") === modelData ? 2 : 1
                                    border.color: (root.activeKeyCfg.bgColor || "") === modelData ? root.colors.accent : root.colors.border
                                    Text {
                                        anchors.centerIn: parent
                                        visible: modelData === ""
                                        text: "A"
                                        font.pixelSize: 10
                                        color: root.colors.muted
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.updateSelectedKey({ bgColor: modelData })
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.tr("streamdeck.inspector.accentColor", null, "Couleur d'accent / actif")
                            font.pixelSize: 12
                            color: root.colors.muted
                        }
                        RowLayout {
                            spacing: 6
                            Repeater {
                                model: root.accentSwatches
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 24; height: 24; radius: 6
                                    color: modelData || root.colors.accent
                                    border.width: (root.activeKeyCfg.activeColor || "") === modelData ? 2 : 1
                                    border.color: (root.activeKeyCfg.activeColor || "") === modelData ? root.colors.text : root.colors.border
                                    Text {
                                        anchors.centerIn: parent
                                        visible: modelData === ""
                                        text: "A"
                                        font.pixelSize: 10
                                        color: "#ffffff"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.updateSelectedKey({ activeColor: modelData })
                                    }
                                }
                            }
                        }
                    }

                    // Footer clear button
                    Studio.StudioButton {
                        objectName: "sdClearKeyBtn"
                        Layout.fillWidth: true
                        text: root.tr("streamdeck.inspector.clear", null, "Vider la touche")
                        onClicked: {
                            if (root.effectiveSerial && root.activePageObj && typeof root.clearKeyReal === "function")
                                root.clearKeyReal(root.effectiveSerial, root.activePageObj.id, root.selectedKeyIndex)
                        }
                    }
                }
            }
        }
    }
}

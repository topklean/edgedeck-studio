import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as StudioPalette
import "StreamDeck.js" as SD

// Embedded in StudioPages when a Stream Deck device is selected in the unified device list.
// Mirrors the exact 3-pane layout of Pages & widgets: Pages (left) · Hardware Grid (center) · Key Inspector (right).
SplitView {
    id: editor
    orientation: Qt.Horizontal

    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property real zoom: 1

    // Unified device switcher props (same list as StudioPageList / StudioHeader)
    property var deckDisplays: []
    property string editedDeckDisplay: ""
    signal selectDeviceRequested(var entry)

    // Selected Stream Deck runtime bindings
    property string serial: ""
    property var device: null
    property var deviceCfg: null
    property int configRevision: 0
    property int liveRevision: 0
    property var pluginActions: []
    property var liveStateProvider: null
    property var obsScenesList: []
    property var obsSceneSourcesProvider: null
    property var obsSourceFiltersProvider: null
    property var obsMacrosList: []
    property var audioNodesList: []
    property var deckPagesList: []

    property var setDevicePageReal: null
    property var addPageReal: null
    property var removePageReal: null
    property var renamePageReal: null
    property var setKeyReal: null
    property var clearKeyReal: null
    property var triggerKeyReal: null

    property int selectedKeyIndex: 0
    property string renamingPageId: ""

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

    readonly property var activePageObj: {
        void configRevision
        return deviceCfg ? SD.getDevicePage(deviceCfg, deviceCfg.activePageId) : null
    }
    readonly property var activeKeyCfg: {
        void configRevision
        if (!deviceCfg || !activePageObj) return SD.defaultKey()
        return SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndex)
    }
    readonly property var unifiedActions: SD.allActions(pluginActions)
    readonly property var activeActionDef: SD.findActionDef(activeKeyCfg.actionType, pluginActions)
    readonly property var currentLiveState: {
        void liveRevision
        void configRevision
        if (typeof liveStateProvider === "function" && serial)
            return liveStateProvider(serial)
        return ({})
    }

    function optionsForParamSource(source) {
        if (source === "obs_scenes") return Array.isArray(obsScenesList) ? obsScenesList : []
        if (source === "obs_sources") {
            const sc = String(activeKeyCfg.params.sceneName || "")
            return (typeof obsSceneSourcesProvider === "function" && sc) ? obsSceneSourcesProvider(sc) : []
        }
        if (source === "obs_filters") {
            const sr = String(activeKeyCfg.params.sourceName || "")
            return (typeof obsSourceFiltersProvider === "function" && sr) ? obsSourceFiltersProvider(sr) : []
        }
        if (source === "obs_macros") return Array.isArray(obsMacrosList) ? obsMacrosList.map(m => m.wid) : []
        if (source === "audio_nodes") return Array.isArray(audioNodesList) ? audioNodesList.map(n => n.key) : []
        if (source === "deck_pages") return Array.isArray(deckPagesList) ? deckPagesList.map(p => p.pid) : []
        if (source === "sd_pages") return (deviceCfg && Array.isArray(deviceCfg.pages)) ? deviceCfg.pages.map(p => p.id) : []
        return []
    }

    onSerialChanged: {
        selectedKeyIndex = 0
        renamingPageId = ""
    }

    function updateSelectedKey(patch) {
        if (!serial || !activePageObj || typeof setKeyReal !== "function") return
        const merged = Object.assign({}, activeKeyCfg, patch)
        if (patch.params !== undefined) merged.params = Object.assign({}, activeKeyCfg.params || {}, patch.params)
        setKeyReal(serial, activePageObj.id, selectedKeyIndex, merged)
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

    handle: Rectangle {
        implicitWidth: 6
        color: (SplitHandle.pressed || SplitHandle.hovered) ? editor.colors.accent : editor.colors.bg
    }

    // =========================================================================
    // PANE 1 (LEFT) — Unified Device Selector + Stream Deck Internal Pages
    // =========================================================================
    Rectangle {
        SplitView.preferredWidth: 224
        SplitView.minimumWidth: 210
        SplitView.maximumWidth: 310
        radius: 12
        color: editor.colors.panel
        border.width: 1
        border.color: editor.colors.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            // Unified device selector (screens + Stream Decks)
            Studio.StudioComboBox {
                id: deviceSelectorCombo
                objectName: "sdPagesDeviceCombo"
                visible: Array.isArray(editor.deckDisplays) && editor.deckDisplays.length > 1
                Layout.fillWidth: true
                implicitHeight: 32
                popupZoom: editor.zoom
                model: (Array.isArray(editor.deckDisplays) ? editor.deckDisplays : []).map(d =>
                    (d.label || d.name) + " · " + d.canvasCols + "×" + d.canvasRows
                )
                currentIndex: {
                    const list = Array.isArray(editor.deckDisplays) ? editor.deckDisplays : []
                    const idx = list.findIndex(d => d.name === editor.editedDeckDisplay)
                    return idx >= 0 ? idx : 0
                }
                onActivated: idx => {
                    const list = Array.isArray(editor.deckDisplays) ? editor.deckDisplays : []
                    if (idx >= 0 && idx < list.length) editor.selectDeviceRequested(list[idx])
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: editor.tr("streamdeck.pages.heading", null, "PAGES")
                    font.pixelSize: 11
                    font.bold: true
                    color: editor.colors.muted
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
                Text {
                    text: editor.device ? (editor.device.cols + "×" + editor.device.rows) : ""
                    font.pixelSize: 11
                    color: editor.colors.muted
                    textFormat: Text.PlainText
                }
            }

            // Pages list (explicit contentWidth to prevent horizontal clipping/overlap)
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: editor.deviceCfg && Array.isArray(editor.deviceCfg.pages) ? editor.deviceCfg.pages : []
                        delegate: Rectangle {
                            id: pageRow
                            required property var modelData
                            objectName: "sdPageRow_" + modelData.id
                            Layout.fillWidth: true
                            implicitHeight: 44
                            radius: 8
                            readonly property bool isCurrent: editor.activePageObj && modelData.id === editor.activePageObj.id
                            readonly property bool isRenaming: editor.renamingPageId === modelData.id
                            color: isCurrent ? editor.colors.selected : (pageBtn.hovered ? editor.colors.hover : editor.colors.surface)
                            border.width: isCurrent ? 2 : 1
                            border.color: isCurrent ? editor.colors.accent : editor.colors.border

                            Button {
                                id: pageBtn
                                anchors.fill: parent
                                flat: true
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                visible: !pageRow.isRenaming
                                background: Item {}
                                contentItem: Item {}
                                onClicked: {
                                    if (editor.serial && typeof editor.setDevicePageReal === "function")
                                        editor.setDevicePageReal(editor.serial, pageRow.modelData.id)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    cursorShape: Qt.PointingHandCursor
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                visible: !pageRow.isRenaming

                                Text {
                                    text: pageRow.modelData.name
                                    font.pixelSize: 13
                                    font.bold: pageRow.isCurrent
                                    color: pageRow.isCurrent ? editor.colors.accentText : editor.colors.text
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                }
                                Studio.StudioButton {
                                    text: "✎"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: editor.renamingPageId = pageRow.modelData.id
                                }
                                Studio.StudioButton {
                                    visible: !!(editor.deviceCfg && editor.deviceCfg.pages && editor.deviceCfg.pages.length > 1)
                                    text: "×"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: {
                                        if (editor.serial && typeof editor.removePageReal === "function")
                                            editor.removePageReal(editor.serial, pageRow.modelData.id)
                                    }
                                }
                            }

                            TextField {
                                visible: pageRow.isRenaming
                                anchors.fill: parent
                                anchors.margins: 5
                                font.pixelSize: 13
                                color: editor.colors.text
                                text: pageRow.modelData.name
                                selectByMouse: true
                                background: Studio.StudioControlBackground {
                                    owner: parent
                                    ink: editor.colors
                                    down: false
                                    focused: parent.activeFocus
                                    radius: 6
                                }
                                onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                                onAccepted: {
                                    if (editor.serial && typeof editor.renamePageReal === "function" && text.trim())
                                        editor.renamePageReal(editor.serial, pageRow.modelData.id, text.trim())
                                    editor.renamingPageId = ""
                                }
                                Keys.onEscapePressed: editor.renamingPageId = ""
                            }
                        }
                    }
                }
            }

            Studio.StudioButton {
                objectName: "sdAddPageBtn"
                Layout.fillWidth: true
                text: "+ " + editor.tr("streamdeck.pages.addNew", null, "Nouvelle page")
                onClicked: {
                    if (editor.serial && typeof editor.addPageReal === "function")
                        editor.addPageReal(editor.serial, "")
                }
            }
        }
    }

    // =========================================================================
    // PANE 2 (CENTER) — Interactive Stream Deck Hardware Bezel & LCD Grid
    // =========================================================================
    Rectangle {
        SplitView.fillWidth: true
        SplitView.minimumWidth: 320
        clip: true
        radius: 12
        color: editor.colors.panel
        border.width: 1
        border.color: editor.colors.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: (editor.device ? (editor.device.label || editor.device.name) : "Stream Deck")
                        + (editor.activePageObj ? (" · " + editor.activePageObj.name) : "")
                    font.pixelSize: 16
                    font.bold: true
                    color: editor.colors.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
                Rectangle {
                    radius: 6
                    implicitWidth: modeBadgeTxt.implicitWidth + 10
                    implicitHeight: 22
                    color: editor.colors.surface
                    border.width: 1
                    border.color: editor.colors.border
                    Text {
                        id: modeBadgeTxt
                        anchors.centerIn: parent
                        font.pixelSize: 11
                        color: editor.colors.muted
                        text: editor.device && editor.device.virtual
                            ? editor.tr("streamdeck.badge.virtual", null, "Virtuel")
                            : (editor.device && editor.device.connected
                                ? editor.tr("streamdeck.badge.usb", null, "USB")
                                : editor.tr("streamdeck.badge.offline", null, "Hors ligne"))
                        textFormat: Text.PlainText
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                readonly property int cols: editor.device ? editor.device.cols : 5
                readonly property int rows: editor.device ? editor.device.rows : 3
                readonly property int spacingPx: cols >= 8 || width < 420 ? 6 : 12
                readonly property int padPx: width < 420 ? 10 : 20
                readonly property int tilePx: {
                    const availW = Math.max(80, width - padPx * 2 - spacingPx * (cols - 1))
                    const availH = Math.max(80, height - padPx * 2 - spacingPx * (rows - 1))
                    return Math.max(28, Math.min(104, Math.floor(Math.min(availW / cols, availH / rows))))
                }

                Rectangle {
                    id: hardwareBezel
                    anchors.centerIn: parent
                    width: parent.cols * parent.tilePx + (parent.cols - 1) * parent.spacingPx + parent.padPx * 2
                    height: parent.rows * parent.tilePx + (parent.rows - 1) * parent.spacingPx + parent.padPx * 2
                    radius: 18
                    color: "#0b0d14"
                    border.width: 2
                    border.color: editor.colors.border

                    Grid {
                        anchors.centerIn: parent
                        columns: hardwareBezel.parent.cols
                        rows: hardwareBezel.parent.rows
                        spacing: hardwareBezel.parent.spacingPx

                        Repeater {
                            model: editor.device ? editor.device.keys : 0
                            delegate: Rectangle {
                                id: keyTile
                                required property int index
                                objectName: "sdKeyTile_" + index
                                width: hardwareBezel.parent.tilePx
                                height: hardwareBezel.parent.tilePx
                                radius: 10
                                clip: true

                                readonly property var kCfg: {
                                    void editor.configRevision
                                    return (editor.deviceCfg && editor.activePageObj)
                                        ? SD.getKeyConfig(editor.deviceCfg, editor.activePageObj.id, index)
                                        : SD.defaultKey()
                                }
                                readonly property var vis: SD.resolveKeyVisual(kCfg, editor.currentLiveState, editor.colors, editor.i18n, editor.pluginActions)
                                readonly property bool isSelected: index === editor.selectedKeyIndex

                                color: vis.bg
                                border.width: isSelected ? 2 : (vis.active ? 2 : 1)
                                border.color: isSelected ? editor.colors.accent : (vis.active ? vis.accent : "#2a3045")

                                Rectangle {
                                    visible: keyTile.vis.actionType !== "none"
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 3
                                    color: keyTile.vis.accent
                                }

                                Text {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.topMargin: 5
                                    anchors.leftMargin: 6
                                    text: String(keyTile.index + 1)
                                    font.pixelSize: 10
                                    color: "#8892b0"
                                    textFormat: Text.PlainText
                                }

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
                                        font.bold: true
                                        color: "#ffffff"
                                        textFormat: Text.PlainText
                                    }
                                }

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
                                        source: editor.iconUrlFor(keyTile.vis.iconPath)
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
                                    textFormat: Text.PlainText
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.selectedKeyIndex = keyTile.index
                                    onDoubleClicked: {
                                        editor.selectedKeyIndex = keyTile.index
                                        if (editor.serial && typeof editor.triggerKeyReal === "function")
                                            editor.triggerKeyReal(editor.serial, keyTile.index)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 12
                color: editor.colors.muted
                text: editor.tr("streamdeck.gridHint", null, "Clic : sélectionner une touche · Double-clic ou « Tester l'appui » : exécuter l'action en direct.")
                textFormat: Text.PlainText
            }
        }
    }

    // =========================================================================
    // PANE 3 (RIGHT) — Selected Key Inspector
    // =========================================================================
    Rectangle {
        SplitView.preferredWidth: 332
        SplitView.minimumWidth: 292
        SplitView.maximumWidth: 462
        radius: 12
        color: editor.colors.panel
        border.width: 1
        border.color: editor.colors.border

        ScrollView {
            anchors.fill: parent
            anchors.margins: 12
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: editor.tr("streamdeck.inspector.title", { index: editor.selectedKeyIndex + 1 }, "Touche #" + (editor.selectedKeyIndex + 1))
                        font.pixelSize: 16
                        font.bold: true
                        color: editor.colors.text
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioButton {
                        objectName: "sdTestKeyBtn"
                        text: editor.tr("streamdeck.inspector.test", null, "Tester l'appui")
                        implicitHeight: 30
                        enabled: editor.activeKeyCfg.actionType !== "none"
                        onClicked: {
                            if (editor.serial && typeof editor.triggerKeyReal === "function")
                                editor.triggerKeyReal(editor.serial, editor.selectedKeyIndex)
                        }
                    }
                }

                // Action selector
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        text: editor.tr("streamdeck.inspector.action", null, "Action")
                        font.pixelSize: 12
                        font.bold: true
                        color: editor.colors.muted
                        textFormat: Text.PlainText
                    }
                    Studio.StudioComboBox {
                        objectName: "sdActionCombo"
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.unifiedActions.map(a => a.labelKey ? editor.tr(a.labelKey, null, a.fallback) : a.fallback)
                        currentIndex: {
                            const idx = editor.unifiedActions.findIndex(a => a.id === editor.activeKeyCfg.actionType)
                            return idx >= 0 ? idx : 0
                        }
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.unifiedActions.length)
                                editor.updateSelectedKey({ actionType: editor.unifiedActions[idx].id })
                        }
                    }
                }

                // OBS Scene
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_scene" || editor.activeKeyCfg.actionType === "obs_source_toggle"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.obsScene", null, "Scène OBS"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.obsScenesList) && editor.obsScenesList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.obsScenesList
                        currentIndex: Math.max(0, editor.obsScenesList.indexOf(String(editor.activeKeyCfg.params.sceneName || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.obsScenesList.length)
                                editor.updateSelectedKey({ params: { sceneName: editor.obsScenesList[idx] } })
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.param.scenePlaceholder", null, "Nom exact de la scène OBS…")
                        text: String(editor.activeKeyCfg.params.sceneName || "")
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ params: { sceneName: text.trim() } })
                    }
                }

                // OBS Source
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_source_toggle" || editor.activeKeyCfg.actionType === "obs_filter_toggle"
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property var sourcesForScene: {
                        const s = String(editor.activeKeyCfg.params.sceneName || "")
                        return (typeof editor.obsSceneSourcesProvider === "function" && s) ? editor.obsSceneSourcesProvider(s) : []
                    }
                    Text { text: editor.tr("streamdeck.param.obsSource", null, "Source OBS"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: parent.sourcesForScene.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: parent.sourcesForScene
                        currentIndex: Math.max(0, parent.sourcesForScene.indexOf(String(editor.activeKeyCfg.params.sourceName || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < parent.sourcesForScene.length)
                                editor.updateSelectedKey({ params: { sourceName: parent.sourcesForScene[idx] } })
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.param.sourcePlaceholder", null, "Nom de la source OBS…")
                        text: String(editor.activeKeyCfg.params.sourceName || "")
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ params: { sourceName: text.trim() } })
                    }
                }

                // OBS Filter
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_filter_toggle"
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property var filtersForSource: {
                        const s = String(editor.activeKeyCfg.params.sourceName || "")
                        return (typeof editor.obsSourceFiltersProvider === "function" && s) ? editor.obsSourceFiltersProvider(s) : []
                    }
                    Text { text: editor.tr("streamdeck.param.obsFilter", null, "Filtre OBS"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: parent.filtersForSource.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: parent.filtersForSource
                        currentIndex: Math.max(0, parent.filtersForSource.indexOf(String(editor.activeKeyCfg.params.filterName || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < parent.filtersForSource.length)
                                editor.updateSelectedKey({ params: { filterName: parent.filtersForSource[idx] } })
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.param.filterPlaceholder", null, "Nom du filtre OBS…")
                        text: String(editor.activeKeyCfg.params.filterName || "")
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ params: { filterName: text.trim() } })
                    }
                }

                // OBS Macro
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_macro"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.obsMacro", null, "Macro OBS (widget existant)"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.obsMacrosList) && editor.obsMacrosList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.obsMacrosList.map(m => m.title)
                        currentIndex: Math.max(0, editor.obsMacrosList.findIndex(m => m.wid === String(editor.activeKeyCfg.params.macroWid || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.obsMacrosList.length)
                                editor.updateSelectedKey({ params: { macroWid: editor.obsMacrosList[idx].wid, macroName: editor.obsMacrosList[idx].title } })
                        }
                    }
                    Text {
                        visible: !Array.isArray(editor.obsMacrosList) || editor.obsMacrosList.length === 0
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.pixelSize: 12
                        color: editor.colors.muted
                        text: editor.tr("streamdeck.param.noMacros", null, "Crée un widget Macro OBS dans Pages et widgets pour le sélectionner ici.")
                    }
                }

                // Audio Mute
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "audio_mute"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.audioNode", null, "Périphérique / source PipeWire"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.audioNodesList) && editor.audioNodesList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.audioNodesList.map(n => n.label)
                        currentIndex: Math.max(0, editor.audioNodesList.findIndex(n => n.key === String(editor.activeKeyCfg.params.nodeKey || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.audioNodesList.length)
                                editor.updateSelectedKey({ params: { nodeKey: editor.audioNodesList[idx].key, nodeLabel: editor.audioNodesList[idx].label } })
                        }
                    }
                }

                // Deck Page
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "deck_page"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.deckPage", null, "Page EdgeDeck cible"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.deckPagesList) && editor.deckPagesList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.deckPagesList.map(p => p.name)
                        currentIndex: Math.max(0, editor.deckPagesList.findIndex(p => p.pid === String(editor.activeKeyCfg.params.pageId || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.deckPagesList.length)
                                editor.updateSelectedKey({ params: { pageId: editor.deckPagesList[idx].pid, pageName: editor.deckPagesList[idx].name } })
                        }
                    }
                }

                // SD internal page
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "sd_page"
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property var sdPages: editor.deviceCfg && Array.isArray(editor.deviceCfg.pages) ? editor.deviceCfg.pages : []
                    Text { text: editor.tr("streamdeck.param.sdPage", null, "Page interne Stream Deck"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: parent.sdPages.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: parent.sdPages.map(p => p.name)
                        currentIndex: Math.max(0, parent.sdPages.findIndex(p => p.id === String(editor.activeKeyCfg.params.targetPageId || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < parent.sdPages.length)
                                editor.updateSelectedKey({ params: { targetPageId: parent.sdPages[idx].id, targetPageName: parent.sdPages[idx].name } })
                        }
                    }
                }

                // Declarative auto-generated parameters for M07 plugin actions
                Repeater {
                    model: (editor.activeActionDef && editor.activeActionDef.isPlugin && Array.isArray(editor.activeActionDef.params))
                        ? editor.activeActionDef.params : []
                    delegate: ColumnLayout {
                        id: dynParam
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property string pKey: String(modelData.key || "")
                        readonly property string pType: String(modelData.type || "string")
                        readonly property var sourceOpts: modelData.source ? editor.optionsForParamSource(modelData.source) : []
                        readonly property var curVal: editor.activeKeyCfg.params && editor.activeKeyCfg.params[pKey] !== undefined
                            ? editor.activeKeyCfg.params[pKey]
                            : (modelData.default !== undefined ? modelData.default : (pType === "bool" ? false : (pType === "int" ? 0 : "")))

                        function commitParam(val) {
                            const patch = {}
                            patch[pKey] = val
                            editor.updateSelectedKey({ params: patch })
                        }

                        Text {
                            text: String(dynParam.modelData.label || dynParam.pKey)
                            font.pixelSize: 12
                            color: editor.colors.muted
                            textFormat: Text.PlainText
                        }

                        Studio.StudioComboBox {
                            visible: dynParam.pType === "string" && dynParam.sourceOpts.length > 0
                            Layout.fillWidth: true
                            popupZoom: editor.zoom
                            model: dynParam.sourceOpts
                            currentIndex: Math.max(0, dynParam.sourceOpts.indexOf(String(dynParam.curVal || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < dynParam.sourceOpts.length)
                                    dynParam.commitParam(dynParam.sourceOpts[idx])
                            }
                        }

                        TextField {
                            visible: dynParam.pType === "string" || dynParam.pType === "color"
                            Layout.fillWidth: true
                            implicitHeight: 34
                            font.pixelSize: 13
                            color: editor.colors.text
                            placeholderTextColor: editor.colors.muted
                            placeholderText: String(dynParam.modelData.placeholder || "")
                            text: String(dynParam.curVal || "")
                            background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                            onEditingFinished: dynParam.commitParam(text.trim())
                        }

                        Studio.StudioComboBox {
                            visible: dynParam.pType === "select" && Array.isArray(dynParam.modelData.options)
                            Layout.fillWidth: true
                            popupZoom: editor.zoom
                            model: Array.isArray(dynParam.modelData.options) ? dynParam.modelData.options : []
                            currentIndex: Math.max(0, model.indexOf(String(dynParam.curVal || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < model.length) dynParam.commitParam(model[idx])
                            }
                        }

                        Studio.StudioSwitch {
                            visible: dynParam.pType === "bool"
                            checked: !!dynParam.curVal
                            onToggled: dynParam.commitParam(checked)
                        }

                        Studio.StudioSlider {
                            visible: dynParam.pType === "int"
                            Layout.fillWidth: true
                            from: Number.isFinite(dynParam.modelData.min) ? dynParam.modelData.min : 0
                            to: Number.isFinite(dynParam.modelData.max) ? dynParam.modelData.max : 100
                            stepSize: 1
                            value: Number(dynParam.curVal) || 0
                            onMoved: dynParam.commitParam(Math.round(value))
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: editor.colors.border }

                // Label
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.label", null, "Libellé personnalisé"); font.pixelSize: 12; color: editor.colors.muted }
                    TextField {
                        objectName: "sdKeyLabelInput"
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.inspector.labelPlaceholder", null, "Automatique si vide…")
                        text: editor.activeKeyCfg.label || ""
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ label: text.trim() })
                    }
                }

                // Icon
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.icon", null, "Icône"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: SD.ICON_PRESETS.map(p => p.label)
                        currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (editor.activeKeyCfg.iconPath || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < SD.ICON_PRESETS.length)
                                editor.updateSelectedKey({ iconPath: SD.ICON_PRESETS[idx].path })
                        }
                    }
                }

                // Background swatches
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.bgColor", null, "Couleur de fond"); font.pixelSize: 12; color: editor.colors.muted }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: editor.colorSwatches
                            delegate: Rectangle {
                                required property string modelData
                                width: 24; height: 24; radius: 6
                                color: modelData || editor.colors.surface
                                border.width: (editor.activeKeyCfg.bgColor || "") === modelData ? 2 : 1
                                border.color: (editor.activeKeyCfg.bgColor || "") === modelData ? editor.colors.accent : editor.colors.border
                                Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: editor.colors.muted }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.updateSelectedKey({ bgColor: modelData })
                                }
                            }
                        }
                    }
                }

                // Accent swatches
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.accentColor", null, "Couleur d'accent / actif"); font.pixelSize: 12; color: editor.colors.muted }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: editor.accentSwatches
                            delegate: Rectangle {
                                required property string modelData
                                width: 24; height: 24; radius: 6
                                color: modelData || editor.colors.accent
                                border.width: (editor.activeKeyCfg.activeColor || "") === modelData ? 2 : 1
                                border.color: (editor.activeKeyCfg.activeColor || "") === modelData ? editor.colors.text : editor.colors.border
                                Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: "#ffffff" }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.updateSelectedKey({ activeColor: modelData })
                                }
                            }
                        }
                    }
                }

                Studio.StudioButton {
                    objectName: "sdClearKeyBtn"
                    Layout.fillWidth: true
                    text: editor.tr("streamdeck.inspector.clear", null, "Vider la touche")
                    onClicked: {
                        if (editor.serial && editor.activePageObj && typeof editor.clearKeyReal === "function")
                            editor.clearKeyReal(editor.serial, editor.activePageObj.id, editor.selectedKeyIndex)
                    }
                }
            }
        }
    }
}

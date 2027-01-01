import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import "../core/Layout.js" as LayoutLogic
import "../core/CanvasDrag.js" as CanvasDrag
import "../widgets/PluginAction.js" as PluginAction
import "../modules/streamdeck/StreamDeck.js" as SD
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../pages"
import "../widgets"
import "../widgets/ObsScene.js" as ObsScene
import "../widgets/ObsSceneGrid.js" as ObsSceneGrid
import "../widgets/ObsSource.js" as ObsSource
import "../widgets/ObsFilter.js" as ObsFilter
import "../widgets/ObsMacro.js" as ObsMacro
import "../widgets/GroupFrame.js" as GroupFrame
import "../widgets/MusicPlayer.js" as MusicPlayer
import "../modules/audio/waveform" as Wave
import "../modules/audio/waveform/Waveform.js" as Waveform
import "StudioPalette.js" as StudioPalette
import "StudioCatalog.js" as CatalogLogic

ColumnLayout {
    id: canvasPanel
    readonly property var editorColors: StudioPalette.forItem(canvasPanel)
    required property var win
    required property real viewportHeight
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    readonly property bool livePreviewEnabled: !win || win.canvasLivePreview !== false
    readonly property bool canvasGridVisible: !win || win.canvasGridVisible !== false
    readonly property bool livePreviewActive: livePreviewEnabled && !!(win && win.visible && win.pagesTab)
    readonly property bool canvasMaximized: !!(win && win.canvasMaximized)
    readonly property bool hasMultipleProfiles: {
        const pm = win && win.service ? win.service.profiles : null
        if (!pm) return false
        pm.revision
        return Array.isArray(pm.profiles) && pm.profiles.length > 1
    }
    function previewStreamFor(accountId) {
        if (!win || !win.service) return ({})
        if (win.service.twitchAccount) win.service.twitchAccount.revision
        return typeof win.service.streamForAccount === "function"
            ? win.service.streamForAccount(accountId)
            : (win.service.stream || ({}))
    }
    function previewMetricData(kind, label, accountId) {
        const svc = win && win.service ? win.service : null
        const m = svc && svc.metrics ? svc.metrics : ({})
        const s = previewStreamFor(accountId)
        const now = svc && svc.now ? svc.now : new Date()
        const loc = i18n ? i18n.qtLocale : null
        const isEn = !!(i18n && i18n.effectiveLocale === "en")
        const gbUnit = isEn ? " GiB" : " Gio"
        const rateUnit = isEn ? " MB/s" : " Mo/s"
        const metric = (k, suffix) => { const v = m[k]; return v === null || v === undefined ? "—" : String(v) + (suffix || "") }
        const streamVal = k => { const v = s[k]; return v === null || v === undefined ? "—" : String(v) }
        const pct = k => { const v = m[k]; return v === null || v === undefined ? -1 : v / 100 }
        const elapsed = seconds => { if (!Number.isFinite(seconds) || seconds < 0) return "—"; return Math.floor(seconds / 3600) + "h " + String(Math.floor(seconds / 60) % 60).padStart(2, "0") + "m" }
        switch (kind) {
        case "cpu": return ["CPU", metric(kind, " %"), "Temp. " + metric("temp", " °C"), pct(kind)]
        case "ram": return ["RAM", metric(kind, " %"), metric("ram_used", gbUnit) + " / " + metric("ram_total", gbUnit), pct(kind)]
        case "gpu": return ["GPU", metric(kind, " %"), m.gpu_name || "", pct(kind)]
        case "vram": return ["VRAM", metric(kind, gbUnit), tr("widget.metric.vramTotal", { value: metric("vram_total", gbUnit) }, metric("vram_total", gbUnit) + " total"), m.vram_total > 0 ? m.vram / m.vram_total : -1]
        case "temp": return [tr("widget.metric.tempLabel", null, "TEMPÉRATURE CPU"), metric(kind, " °C"), tr("widget.metric.tempDetail", null, "Capteurs hwmon"), -1]
        case "disk": return [tr("widget.metric.diskLabel", null, "DISQUE /"), metric(kind, " %"), tr("widget.metric.diskFree", { value: metric("disk_free", gbUnit) }, metric("disk_free", gbUnit) + " libres"), pct(kind)]
        case "rx": return [tr("widget.metric.rxLabel", null, "RÉCEPTION"), metric(kind, rateUnit), tr("widget.metric.interfaces", null, "Interfaces cumulées"), -1]
        case "tx": return [tr("widget.metric.txLabel", null, "ÉMISSION"), metric(kind, rateUnit), tr("widget.metric.interfaces", null, "Interfaces cumulées"), -1]
        case "uptime": return [tr("widget.metric.uptimeLabel", null, "UPTIME"), elapsed(m.uptime), tr("widget.metric.sinceBoot", null, "Depuis le démarrage"), -1]
        case "viewers": return [tr("widget.metric.viewersLabel", null, "SPECTATEURS"), streamVal("viewers"), s.channel || s.message || "Helix", -1]
        case "peak": return [tr("widget.metric.peakLabel", null, "PIC OBSERVÉ"), streamVal("peak"), tr("widget.metric.sessionCollected", null, "Session collectée"), -1]
        case "average": return [tr("widget.metric.averageLabel", null, "MOYENNE OBSERVÉE"), streamVal("average"), tr("widget.metric.samples", { count: streamVal("samples") }, streamVal("samples") + " échantillons"), -1]
        case "duration": return [tr("widget.metric.durationLabel", null, "DURÉE LIVE"), s.started ? elapsed((now.getTime() - Date.parse(s.started)) / 1000) : "—", s.channel || "", -1]
        case "streamtitle": return [s.channel || "TWITCH", s.title || s.message || "—", s.category || "", -1]
        case "clock": return [tr("widget.clock.label", null, "HEURE"), loc ? loc.toString(now, "HH:mm:ss") : Qt.formatTime(now, "HH:mm:ss"), "", -1]
        case "date": return [tr("widget.date.label", null, "DATE"), loc ? loc.toString(now, isEn ? "ddd, MMM d, yyyy" : "ddd d MMM yyyy") : Qt.formatDate(now, "ddd d MMM yyyy"), "", -1]
        case "text": return ["", label || tr("widget.text.defaultLabel", null, "Note"), "", -1]
        default: return ["", "—", "", -1]
        }
    }
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function widgetLabel(kind) {
        const s = win && win.store ? win.store.spec(kind) : null
        return CatalogLogic.widgetName(s, i18n) || (s ? s.name : kind)
    }
    readonly property string localeTag: i18n ? i18n.effectiveLocale : ""
    function brandIcon(kind) { return CatalogLogic.brandIcon(kind) }
    function categoryIconInfo(group) { return CatalogLogic.categoryIconInfo(group) }
    property string selectedCategoryId: ""
    property bool useCategoryPills: true
    property bool catalogCollapsed: !!(win && win.catalogCollapsed)
    property bool catalogRailCollapsed: !!(win && win.catalogRailCollapsed)
    property bool catalogCompactMode: !!(win && win.catalogCompactMode)
    property real canvasSplitRatio: CatalogLogic.clampCanvasRatio(win ? win.catalogCanvasRatio : 0.43)
    readonly property var effectiveCatalog: {
        void(localeTag)
        const raw = win && win.store && Array.isArray(win.store.catalog) ? win.store.catalog : []
        const base = raw.filter(s => s && s.kind !== "plugin_action" && s.kind !== "obs_macro")
        const rt = win && win.service ? win.service.streamDeckRuntime : null
        const acts = rt && Array.isArray(rt.pluginActions) ? rt.pluginActions : []
        for (let i = 0; i < acts.length; ++i) {
            const act = acts[i]
            if (!act || !act.id) continue
            const targets = Array.isArray(act.targets) ? act.targets : []
            if (targets.indexOf("deck") < 0) continue
            const catLow = String(act.category || "").toLowerCase()
            const svcs = Array.isArray(act.services) ? act.services : []
            const grp = (catLow.indexOf("obs") >= 0 || svcs.indexOf("obs") >= 0) ? "OBS"
                : (catLow.indexOf("cam") >= 0 || svcs.indexOf("camera") >= 0) ? "Caméra"
                : "Utilitaires"
            base.push({
                kind: "plugin_action::" + act.id,
                name: SD.describeAction(act, i18n).title,
                group: grp,
                w: 10,
                h: 6,
                mw: 5,
                mh: 4
            })
        }
        const nativeDeckActs = SD.deckCatalogEntries(i18n)
        for (let j = 0; j < nativeDeckActs.length; ++j) base.push(nativeDeckActs[j])
        return base
    }
    readonly property var railModel: {
        void(localeTag)
        return CatalogLogic.buildRailEntries(effectiveCatalog, "", i18n)
    }
    readonly property var pageKindCounts: {
        if (win && win.store) win.store.revision
        const pid = win && win.store ? win.store.currentPage : ""
        const map = Object.create(null)
        if (!win || !win.store || !pid) return map
        const list = win.store.items(pid)
        for (let i = 0; i < list.length; ++i) {
            const item = list[i]
            const k = item && item.kind ? item.kind : ""
            if (!k) continue
            map[k] = (map[k] || 0) + 1
            if (k === "plugin_action" && item.wid) {
                const eff = JSON.parse(PluginAction.effective(win.store, item.wid))
                if (eff && eff.actionId) {
                    const ak = "plugin_action::" + eff.actionId
                    map[ak] = (map[ak] || 0) + 1
                }
            }
        }
        return map
    }
    readonly property int currentPageWidgetCount: {
        if (win && win.store) win.store.revision
        const pid = win && win.store ? win.store.currentPage : ""
        if (!win || !win.store || !pid) return 0
        return win.store.items(pid).length
    }
    function openWidgetGallery(initialCategory) {
        if (widgetGalleryDialog) widgetGalleryDialog.openGallery(initialCategory || "")
    }
    property bool editingPageTitle: false

    function startPageTitleEdit() {
        if (!win.store.ready) return
        editingPageTitle = true
    }

    function commitPageTitleEdit(value) {
        if (!editingPageTitle) return
        editingPageTitle = false
        if (win.store.renamePage) win.store.renamePage(value, win.store.currentPage)
        win.restoreSelectionFocus()
    }

    function cancelPageTitleEdit() {
        if (!editingPageTitle) return
        editingPageTitle = false
        win.restoreSelectionFocus()
    }

    function addCatalogWidget(kind) {
        const before = win.store.selectedWidget
        if (typeof kind === "string" && kind.indexOf("plugin_action::") === 0) {
            const actionId = kind.slice("plugin_action::".length)
            win.store.addWidget("plugin_action")
            if (win.store.selectedWidget && win.store.selectedWidget !== before) {
                win.store.setPluginSetting(win.store.selectedWidget, PluginAction.contract, "actionId", actionId)
                if (actionId === "sd_sleep")
                    win.store.setPluginSetting(win.store.selectedWidget, PluginAction.contract, "paramsJson", JSON.stringify({ allDevices: true }))
                win.restoreSelectionFocus()
            }
            return
        }
        win.store.addWidget(kind)
        if (win.store.selectedWidget && win.store.selectedWidget !== before) {
            if (LayoutLogic.isTwitchWidget(kind) && win.service && win.service.twitchAccount
                    && win.service.twitchAccount.accountCount === 1
                    && win.service.twitchAccount.accounts[0] && win.service.twitchAccount.accounts[0].user_id) {
                win.store.setOption(win.store.selectedWidget, "twitchAccountId", win.service.twitchAccount.accounts[0].user_id)
            }
            win.restoreSelectionFocus()
        }
    }

    onVisibleChanged: if (!visible) {
        editingPageTitle = false
        preview.hoveredWidgetId = ""
        preview.resetDragVisual()
    }
    Connections {
        target: win.store
        function onCurrentPageChanged() {
            canvasPanel.editingPageTitle = false
            preview.hoveredWidgetId = ""
            preview.resetDragVisual()
        }
    }

    component CanvasToolButton: Button {
        id: toolBtn
        required property string iconFile
        required property string tip
        property bool active: false
        property bool destructive: false
        readonly property color glyphColor: !enabled
            ? canvasPanel.editorColors.disabled
            : active ? canvasPanel.editorColors.accentText
            : (destructive && (hovered || down)) ? canvasPanel.editorColors.danger
            : hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.text

        width: 28
        height: 28
        implicitWidth: 28
        implicitHeight: 28
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        background: StudioControlBackground {
            owner: toolBtn
            ink: canvasPanel.editorColors
            selected: toolBtn.active
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: Qt.resolvedUrl("icons/actions/" + toolBtn.iconFile)
                sourceSize: Qt.size(30, 30)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: toolBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        Design.EdgeToolTip {
            palette: canvasPanel.editorColors
            uiScale: canvasPanel.win && canvasPanel.win.uiScale ? canvasPanel.win.uiScale : 1
            id: toolTip
            visible: toolBtn.hovered && toolBtn.tip.length > 0
            delay: 300
            text: toolBtn.tip
        }
    }

    component GridSizeChip: Button {
        id: sizeChip
        required property string sizeKey
        required property string labelText
        required property string tip
        readonly property bool selectedChip: preview.gridSizeKey === sizeKey

        objectName: "canvasGridSize_" + sizeKey
        implicitWidth: 34
        implicitHeight: 26
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        onClicked: if (win && win.changeCanvasGridSize) win.changeCanvasGridSize(sizeKey)
        background: StudioControlBackground {
            owner: sizeChip
            ink: canvasPanel.editorColors
            selected: sizeChip.selectedChip
        }
        contentItem: Text {
            text: sizeChip.labelText
            font.pixelSize: 11
            font.bold: sizeChip.selectedChip
            color: sizeChip.selectedChip ? canvasPanel.editorColors.accentText
                : sizeChip.hovered ? canvasPanel.editorColors.text : canvasPanel.editorColors.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
        }
        Design.EdgeToolTip {
            palette: canvasPanel.editorColors
            uiScale: canvasPanel.win && canvasPanel.win.uiScale ? canvasPanel.win.uiScale : 1
            id: chipTip
            visible: sizeChip.hovered && sizeChip.tip.length > 0
            delay: 300
            text: sizeChip.tip
        }
    }

    Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumWidth:0; spacing:8
    StudioSection {
        id: previewSlot
        objectName: "canvasPreviewSlot"
        theme: canvasPanel.editorColors
        clip: true
        readonly property int canvasCols: win && win.store && win.store.canvasCols ? win.store.canvasCols : 64
        readonly property int canvasRows: win && win.store && win.store.canvasRows ? win.store.canvasRows : 18
        readonly property int headerChromeHeight: 62
        readonly property real maxFrameHeight: Math.max(180, Math.round(Math.max(1, width - 36) * canvasRows / canvasCols + 16 + headerChromeHeight))
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 180

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                // Unified modern canvas toolbar (matches ui.png): page title + undo/redo + delete + snap/grid + zoom control.
                RowLayout {
                    id: canvasShortcutBar
                    objectName: "canvasShortcutBar"
                    Layout.fillWidth: true
                    spacing: 6

                    // Dedicated quick-nav pill: Open selected virtual Stream Deck (placed before page title, matching sdBackToDeckPill).
                    Rectangle {
                        objectName: "canvasStreamDeckNavPill"
                        visible: !!(win.selected && win.selected.kind === "streamdeck_pad" && win.store.ready)
                        Layout.preferredHeight: 34
                        implicitWidth: sdNavRow.implicitWidth + 8
                        radius: 9
                        color: canvasPanel.editorColors.surface
                        border.width: 1
                        border.color: canvasPanel.editorColors.accent

                        RowLayout {
                            id: sdNavRow
                            anchors.centerIn: parent
                            spacing: 4

                            CanvasToolButton {
                                objectName: "canvasConfigureStreamDeckButton"
                                iconFile: "sliders.svg"
                                active: true
                                enabled: !!(win.selected && win.selected.kind === "streamdeck_pad" && win.store.ready)
                                tip: canvasPanel.tr("studio.catalog.configureStreamDeck", null, "Configurer les touches du Stream Deck virtuel")
                                onClicked: {
                                    if (win && typeof win.openStreamDeckEditorForWidget === "function" && win.selected)
                                        win.openStreamDeckEditorForWidget(win.store.currentPage, win.selected.wid)
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: canvasTitleRow
                        spacing: 4
                        StudioHeading {
                            objectName: "canvasPageTitle"
                            visible: !canvasPanel.editingPageTitle
                            Layout.fillWidth: false
                            Layout.maximumWidth: Math.max(90, Math.min(220, canvasPanel.width * 0.28))
                            theme: canvasPanel.editorColors
                            text: win.pageName()
                        }
                        Button {
                            id: canvasRenameBtn
                            objectName: "canvasPageRenameButton"
                            visible: !canvasPanel.editingPageTitle
                            enabled: win.store.ready
                            width: 24
                            height: 24
                            implicitWidth: 24
                            implicitHeight: 24
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: canvasPanel.tr("studio.catalog.renamePage", null, "Renommer la page")
                            opacity: canvasRenameBtn.hovered ? 1.0 : 0.62
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }
                            onClicked: canvasPanel.startPageTitleEdit()
                            background: Rectangle {
                                radius: 6
                                color: canvasRenameBtn.down ? canvasPanel.editorColors.pressed
                                    : canvasRenameBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                            }
                            contentItem: Item {
                                Image {
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 14
                                    source: Qt.resolvedUrl("icons/actions/edit.svg")
                                    sourceSize: Qt.size(28, 28)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    layer.enabled: canvasRenameBtn.visible
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: canvasRenameBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                        autoPaddingEnabled: false
                                    }
                                }
                            }
                            Design.EdgeToolTip {
                                palette: canvasPanel.editorColors
                                uiScale: canvasPanel.win && canvasPanel.win.uiScale ? canvasPanel.win.uiScale : 1
                                id: canvasRenameTip
                                visible: canvasRenameBtn.hovered
                                delay: 300
                                text: canvasPanel.tr("studio.catalog.renamePage", null, "Renommer la page")
                            }
                        }
                        TextField {
                            id: canvasTitleField
                            objectName: "canvasPageTitleField"
                            visible: canvasPanel.editingPageTitle
                            Layout.preferredWidth: 180
                            Layout.maximumWidth: 260
                            implicitHeight: 28
                            padding: 4
                            leftPadding: 8
                            rightPadding: 8
                            font.pixelSize: 14
                            font.bold: true
                            color: canvasPanel.editorColors.text
                            selectionColor: canvasPanel.editorColors.accent
                            selectedTextColor: canvasPanel.editorColors.onAccent
                            maximumLength: 80
                            selectByMouse: true
                            background: Rectangle {
                                radius: 7
                                color: canvasPanel.editorColors.bg
                                border.width: 1.5
                                border.color: canvasPanel.editorColors.accent
                            }
                            onVisibleChanged: {
                                if (visible) {
                                    text = win.pageName()
                                    forceActiveFocus()
                                    selectAll()
                                }
                            }
                            onAccepted: canvasPanel.commitPageTitleEdit(text)
                            onActiveFocusChanged: {
                                if (!activeFocus && canvasPanel.editingPageTitle)
                                    canvasPanel.commitPageTitleEdit(text)
                            }
                            Keys.onEscapePressed: event => {
                                event.accepted = true
                                canvasPanel.cancelPageTitleEdit()
                            }
                        }
                        Button {
                            id: canvasConfirmBtn
                            objectName: "canvasPageTitleConfirm"
                            visible: canvasPanel.editingPageTitle
                            width: 24
                            height: 24
                            implicitWidth: 24
                            implicitHeight: 24
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: canvasPanel.tr("studio.catalog.confirmPageTitle", null, "Valider le titre de la page")
                            onClicked: canvasPanel.commitPageTitleEdit(canvasTitleField.text)
                            background: Rectangle {
                                radius: 6
                                color: canvasConfirmBtn.down ? canvasPanel.editorColors.pressed
                                    : canvasConfirmBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                            }
                            contentItem: Item {
                                Image {
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 14
                                    source: Qt.resolvedUrl("icons/actions/check.svg")
                                    sourceSize: Qt.size(28, 28)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    layer.enabled: canvasConfirmBtn.visible
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: canvasPanel.editorColors.accent
                                        autoPaddingEnabled: false
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Primary button: Open Widget Gallery modal (Ctrl+K).
                    Button {
                        id: addWidgetBtn
                        objectName: "canvasAddWidgetButton"
                        enabled: win.store.ready
                        Layout.preferredHeight: 34
                        leftPadding: 12
                        rightPadding: 12
                        topPadding: 0
                        bottomPadding: 0
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        Accessible.name: canvasPanel.tr("studio.gallery.addWidgetButton", null, "Ajouter un widget")
                        onClicked: canvasPanel.openWidgetGallery("")

                        background: Rectangle {
                            radius: 9
                            color: addWidgetBtn.down ? canvasPanel.editorColors.pressed
                                : addWidgetBtn.hovered ? Qt.lighter(canvasPanel.editorColors.accent, 1.08)
                                : canvasPanel.editorColors.accent
                            Behavior on color { ColorAnimation { duration: 100 } }
                        }

                        contentItem: RowLayout {
                            spacing: 6
                            Text {
                                text: "+"
                                font.pixelSize: 15
                                font.bold: true
                                color: canvasPanel.editorColors.onAccent
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                            }
                            Text {
                                visible: canvasPanel.width >= 620
                                text: canvasPanel.tr("studio.gallery.addWidgetShort", null, "Ajouter")
                                font.pixelSize: 12
                                font.bold: true
                                color: canvasPanel.editorColors.onAccent
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                            }
                        }

                        Design.EdgeToolTip {
                            palette: canvasPanel.editorColors
                            uiScale: canvasPanel.win && canvasPanel.win.uiScale ? canvasPanel.win.uiScale : 1
                            visible: addWidgetBtn.hovered
                            delay: 250
                            text: canvasPanel.tr("studio.gallery.addWidgetTip", null, "Ouvrir la galerie de widgets (Ctrl+K)")
                        }
                    }

                    // Pill group: Undo / Redo / Delete.
                    Rectangle {
                        Layout.preferredHeight: 34
                        implicitWidth: historyRow.implicitWidth + 8
                        radius: 9
                        color: canvasPanel.editorColors.surface
                        border.width: 1
                        border.color: canvasPanel.editorColors.border

                        RowLayout {
                            id: historyRow
                            anchors.centerIn: parent
                            spacing: 4

                            CanvasToolButton {
                                objectName: "canvasUndoButton"
                                iconFile: "undo.svg"
                                enabled: win.store.ready && !!win.store.canUndo
                                tip: win.store.canUndo
                                    ? canvasPanel.tr("studio.catalog.undoCount", { count: win.store.undoCount }, "Annuler (" + win.store.undoCount + "/10) · Ctrl+Z")
                                    : canvasPanel.tr("studio.catalog.undo", null, "Annuler · Ctrl+Z")
                                onClicked: win.undoAction()
                            }

                            CanvasToolButton {
                                objectName: "canvasRedoButton"
                                iconFile: "redo.svg"
                                enabled: win.store.ready && !!win.store.canRedo
                                tip: win.store.canRedo
                                    ? canvasPanel.tr("studio.catalog.redoCount", { count: win.store.redoCount }, "Refaire (" + win.store.redoCount + "/10) · Ctrl+Shift+Z")
                                    : canvasPanel.tr("studio.catalog.redo", null, "Refaire · Ctrl+Shift+Z")
                                onClicked: win.redoAction()
                            }

                            Rectangle {
                                width: 1
                                height: 16
                                color: canvasPanel.editorColors.border
                                opacity: 0.7
                            }

                            CanvasToolButton {
                                objectName: "canvasDeleteWidgetButton"
                                iconFile: "trash.svg"
                                destructive: true
                                enabled: win.selectedCount > 0 && win.store.ready
                                tip: win.selectedCount > 1
                                    ? canvasPanel.tr("studio.catalog.deleteSelectedMany", { count: win.selectedCount }, "Supprimer les " + win.selectedCount + " widgets sélectionnés (Suppr)")
                                    : canvasPanel.tr("studio.catalog.deleteSelectedOne", null, "Supprimer le widget sélectionné (Suppr)")
                                onClicked: win.requestSelectionDeletion()
                            }
                        }
                    }

                    // Pill group: Copy / Paste | Transfer to another profile.
                    Rectangle {
                        objectName: "canvasClipboardPill"
                        Layout.preferredHeight: 34
                        implicitWidth: clipRow.implicitWidth + 8
                        radius: 9
                        color: canvasPanel.editorColors.surface
                        border.width: 1
                        border.color: canvasPanel.editorColors.border

                        RowLayout {
                            id: clipRow
                            anchors.centerIn: parent
                            spacing: 4

                            CanvasToolButton {
                                objectName: "copyWidgetButton"
                                iconFile: "copy.svg"
                                enabled: win.selectedCount > 0 && win.store.ready
                                tip: win.selectedCount > 1
                                    ? canvasPanel.tr("studio.inspector.copyMany", { count: win.selectedCount }, "Copier " + win.selectedCount + " widgets (Ctrl+C)")
                                    : canvasPanel.tr("studio.inspector.copyOne", null, "Copier le widget (Ctrl+C)")
                                onClicked: win.copySelectedWidget()
                            }

                            CanvasToolButton {
                                objectName: "pasteWidgetButton"
                                iconFile: "paste.svg"
                                active: win.store.hasClipboardWidget
                                enabled: win.store.hasClipboardWidget && win.store.ready
                                tip: win.store.hasClipboardWidget
                                    ? canvasPanel.tr("studio.inspector.pasteLabel", { label: win.store.clipboardLabel }, "Coller « " + win.store.clipboardLabel + " » (Ctrl+V)")
                                    : canvasPanel.tr("studio.inspector.paste", null, "Coller (Ctrl+V)")
                                onClicked: win.pasteWidget()
                            }

                            Rectangle {
                                width: 1
                                height: 16
                                color: canvasPanel.editorColors.border
                                opacity: 0.7
                            }

                            CanvasToolButton {
                                objectName: "transferWidgetButton"
                                iconFile: "transfer.svg"
                                enabled: win.selectedCount > 0 && win.store.ready && canvasPanel.hasMultipleProfiles
                                tip: canvasPanel.hasMultipleProfiles
                                    ? (win.selectedCount > 1
                                        ? canvasPanel.tr("studio.inspector.transferMany", { count: win.selectedCount }, "Copier / déplacer " + win.selectedCount + " widgets vers un autre profil")
                                        : canvasPanel.tr("studio.inspector.transferOne", null, "Copier / déplacer ce widget vers un autre profil"))
                                    : canvasPanel.tr("studio.inspector.transferNeedProfile", null, "Crée un second profil pour transférer des widgets")
                                onClicked: if (win.openProfileTransfer) win.openProfileTransfer({ section: "widgets", widgets: win.selectedIds.slice() })
                            }
                        }
                    }

                    // Pill group: Snap magnet + Grid density selector.
                    Rectangle {
                        Layout.preferredHeight: 34
                        implicitWidth: gridPillRow.implicitWidth + 10
                        radius: 9
                        color: canvasPanel.editorColors.surface
                        border.width: 1
                        border.color: canvasPanel.editorColors.border

                        RowLayout {
                            id: gridPillRow
                            anchors.centerIn: parent
                            spacing: 5

                            CanvasToolButton {
                                objectName: "canvasLivePreviewButton"
                                iconFile: "eye.svg"
                                active: canvasPanel.livePreviewEnabled
                                tip: active
                                    ? canvasPanel.tr("studio.catalog.livePreviewOnTip", null, "Aperçu en direct synchronisé avec le Deck activé (cliquer pour vue légère)")
                                    : canvasPanel.tr("studio.catalog.livePreviewOffTip", null, "Aperçu en direct désactivé (cliquer pour synchroniser avec le Deck)")
                                onClicked: if (win && typeof win.canvasLivePreview === "boolean") win.canvasLivePreview = !win.canvasLivePreview
                            }

                            Rectangle {
                                width: 1
                                height: 16
                                color: canvasPanel.editorColors.border
                                opacity: 0.7
                            }

                            CanvasToolButton {
                                objectName: "canvasSnapToggleButton"
                                iconFile: "magnet.svg"
                                active: !win || win.canvasSnapToGrid !== false
                                tip: active
                                    ? canvasPanel.tr("studio.catalog.snapOnTip", null, "Aimant de grille activé (cliquer pour placement libre)")
                                    : canvasPanel.tr("studio.catalog.snapOffTip", null, "Aimant de grille désactivé (cliquer pour magnétiser)")
                                onClicked: if (win && typeof win.canvasSnapToGrid === "boolean") win.canvasSnapToGrid = !win.canvasSnapToGrid
                            }

                            Rectangle {
                                width: 1
                                height: 16
                                color: canvasPanel.editorColors.border
                                opacity: 0.7
                            }

                            RowLayout {
                                id: gridSizeSelector
                                objectName: "canvasGridSizeSelector"
                                spacing: 3

                                CanvasToolButton {
                                    objectName: "canvasGridVisibleButton"
                                    iconFile: "grid.svg"
                                    active: canvasPanel.canvasGridVisible
                                    tip: active
                                        ? canvasPanel.tr("studio.catalog.gridVisibleOnTip", null, "Grille visible (cliquer pour masquer la grille)")
                                        : canvasPanel.tr("studio.catalog.gridVisibleOffTip", null, "Grille masquée (cliquer pour afficher la grille)")
                                    onClicked: if (win && typeof win.canvasGridVisible === "boolean") win.canvasGridVisible = !win.canvasGridVisible
                                }

                                GridSizeChip {
                                    sizeKey: "half"
                                    labelText: "÷2"
                                    tip: canvasPanel.tr("studio.catalog.gridHalfTip", null, "Taille de grille divisée par 2 (128 × 36)")
                                }
                                GridSizeChip {
                                    sizeKey: "normal"
                                    labelText: "1×"
                                    tip: canvasPanel.tr("studio.catalog.gridNormalTip", null, "Taille de grille actuelle (64 × 18)")
                                }
                                GridSizeChip {
                                    sizeKey: "double"
                                    labelText: "×2"
                                    tip: canvasPanel.tr("studio.catalog.gridDoubleTip", null, "Taille de grille multipliée par 2 (32 × 9)")
                                }
                            }
                        }
                    }

                    // Pill: Maximize / restore canvas preview to fill the entire Studio window.
                    Rectangle {
                        objectName: "canvasMaximizePill"
                        visible: !!(win && typeof win.canvasMaximized === "boolean")
                        Layout.preferredHeight: 34
                        implicitWidth: maxBtn.implicitWidth + 8
                        radius: 9
                        color: canvasPanel.editorColors.surface
                        border.width: 1
                        border.color: canvasPanel.canvasMaximized ? canvasPanel.editorColors.accent : canvasPanel.editorColors.border

                        CanvasToolButton {
                            id: maxBtn
                            objectName: "canvasMaximizeButton"
                            anchors.centerIn: parent
                            iconFile: canvasPanel.canvasMaximized ? "canvas-restore.svg" : "canvas-maximize.svg"
                            active: canvasPanel.canvasMaximized
                            tip: canvasPanel.canvasMaximized
                                ? canvasPanel.tr("studio.catalog.restoreTip", null, "Quitter l’aperçu maximisé et restaurer les panneaux Studio")
                                : canvasPanel.tr("studio.catalog.maximizeTip", null, "Maximiser l’aperçu dans toute la fenêtre Studio")
                            onClicked: if (win && typeof win.canvasMaximized === "boolean") win.canvasMaximized = !win.canvasMaximized
                        }
                    }
                }

                Rectangle {
                    id: previewStage
                    objectName: "canvasPreviewStage"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: canvasPanel.editorColors.bg
                    border.width: 1
                    border.color: canvasPanel.editorColors.border
                    clip: true

                    Rectangle {
                        id: previewFrame
                        readonly property int stagePadding: 20
                        readonly property real innerW: Math.max(1, Math.min(previewStage.width - stagePadding * 2 - 16, (previewStage.height - stagePadding * 2 - 16) * previewSlot.canvasCols / previewSlot.canvasRows))
                        readonly property real innerH: innerW * previewSlot.canvasRows / previewSlot.canvasCols
                        width: innerW + 16
                        height: innerH + 16
                        anchors.centerIn: parent
                        radius: 8
                        color: canvasPanel.editorColors.panel
                        border.width: 1
                        border.color: canvasPanel.editorColors.border

                Rectangle {
                    id:preview; anchors.centerIn:parent; width:previewFrame.innerW; height:previewFrame.innerH; color:win.store.theme.bg; clip:true
            property real cell: width / previewSlot.canvasCols
            property real cellY: height / previewSlot.canvasRows
            readonly property string gridSizeKey: win && win.effectiveCanvasGridSize ? win.effectiveCanvasGridSize : "half"
            readonly property real gridStep: win && win.canvasGridStep ? win.canvasGridStep : 0.5
            readonly property real snapStep: win && win.effectiveSnapStep ? win.effectiveSnapStep : 0.5
            readonly property int gridCols: Math.round(previewSlot.canvasCols / gridStep)
            readonly property int gridRows: Math.round(previewSlot.canvasRows / gridStep)
            property bool marqueeActive: false
            property real marqueeX: 0
            property real marqueeY: 0
            property real marqueeW: 0
            property real marqueeH: 0
            property bool dragVisualActive: false
            property bool dragSettling: false
            property bool suppressBlockAnim: false
            property var dragMovingIds: ({})
            property real dragOffsetX: 0
            property real dragOffsetY: 0
            property real dragMinOffsetX: 0
            property real dragMaxOffsetX: 0
            property real dragMinOffsetY: 0
            property real dragMaxOffsetY: 0
            property var dragTargetRects: []
            property var dragPushedMap: ({})
            property var pendingDragPlan: null
            property string lastDragCellKey: ""
            property var dragOriginsList: []
            property var dragBasePageItems: []

            function resetDragVisual() {
                canvasSettleAnim.stop()
                dragVisualActive = false
                dragSettling = false
                dragMovingIds = ({})
                dragOffsetX = 0
                dragOffsetY = 0
                dragTargetRects = []
                dragPushedMap = ({})
                pendingDragPlan = null
                lastDragCellKey = ""
                dragOriginsList = []
                dragBasePageItems = []
            }

            function beginDragVisual(origins) {
                if (dragSettling) {
                    canvasSettleAnim.stop()
                    finishDragSettle()
                }
                const movingMap = {}
                let minX = previewSlot.canvasCols, minY = previewSlot.canvasRows, maxX = 0, maxY = 0
                for (let i = 0; i < origins.length; ++i) {
                    const o = origins[i]
                    movingMap[o.wid] = true
                    minX = Math.min(minX, o.gx)
                    minY = Math.min(minY, o.gy)
                    maxX = Math.max(maxX, o.gx + o.gw)
                    maxY = Math.max(maxY, o.gy + o.gh)
                }
                dragOriginsList = origins
                dragBasePageItems = win.store.items(win.store.currentPage)
                dragMovingIds = movingMap
                dragMinOffsetX = -minX * cell
                dragMaxOffsetX = (previewSlot.canvasCols - maxX) * cell
                dragMinOffsetY = -minY * cellY
                dragMaxOffsetY = (previewSlot.canvasRows - maxY) * cellY
                dragOffsetX = 0
                dragOffsetY = 0
                dragTargetRects = origins.map(o => ({wid: o.wid, gx: o.gx, gy: o.gy, gw: o.gw, gh: o.gh}))
                dragPushedMap = ({})
                pendingDragPlan = {moving: dragTargetRects, pushed: [], cdx: 0, cdy: 0, cost: 0}
                lastDragCellKey = ""
                dragSettling = false
                dragVisualActive = true
            }

            function updateDragVisual(rawPxDx, rawPxDy) {
                if (!dragVisualActive || dragSettling) return
                const clampedX = Math.max(dragMinOffsetX, Math.min(dragMaxOffsetX, rawPxDx))
                const clampedY = Math.max(dragMinOffsetY, Math.min(dragMaxOffsetY, rawPxDy))
                dragOffsetX = clampedX
                dragOffsetY = clampedY
                const rawCellDx = clampedX / Math.max(0.001, cell)
                const rawCellDy = clampedY / Math.max(0.001, cellY)
                const qx = LayoutLogic.roundGrid(rawCellDx, snapStep)
                const qy = LayoutLogic.roundGrid(rawCellDy, snapStep)
                const key = qx + ":" + qy + ":" + snapStep
                if (key === lastDragCellKey) return
                lastDragCellKey = key
                const plan = CanvasDrag.resolveDrag(dragOriginsList, dragBasePageItems, rawCellDx, rawCellDy, snapStep, {cols: previewSlot.canvasCols, rows: previewSlot.canvasRows})
                if (!plan) return
                pendingDragPlan = plan
                dragTargetRects = plan.moving
                const pMap = {}
                for (let i = 0; i < plan.pushed.length; ++i) {
                    const p = plan.pushed[i]
                    pMap[p.wid] = {gx: p.gx, gy: p.gy}
                }
                dragPushedMap = pMap
                if ((Math.abs(plan.cdx) > 1e-6 || Math.abs(plan.cdy) > 1e-6) && win && win.store && typeof win.store.markPendingSave === "function")
                    win.store.markPendingSave()
            }

            function startDragSettle() {
                if (!dragVisualActive) return
                const plan = pendingDragPlan
                if (!plan) {
                    resetDragVisual()
                    return
                }
                dragSettling = true
                settleDxAnim.to = plan.cdx * cell
                settleDyAnim.to = plan.cdy * cellY
                canvasSettleAnim.restart()
            }

            function finishDragSettle() {
                if (!dragVisualActive && !dragSettling) return
                const plan = pendingDragPlan
                suppressBlockAnim = true
                if (plan && (Math.abs(plan.cdx) > 1e-6 || Math.abs(plan.cdy) > 1e-6 || plan.pushed.length > 0)) {
                    const updates = plan.moving.concat(plan.pushed)
                    win.store.applyWidgetPositions(updates)
                } else if (win && win.store && typeof win.store.clearPendingSave === "function") {
                    win.store.clearPendingSave()
                }
                resetDragVisual()
                Qt.callLater(function() { preview.suppressBlockAnim = false })
            }

            ParallelAnimation {
                id: canvasSettleAnim
                NumberAnimation {
                    id: settleDxAnim
                    target: preview
                    property: "dragOffsetX"
                    duration: 130
                    easing.type: Easing.Linear
                }
                NumberAnimation {
                    id: settleDyAnim
                    target: preview
                    property: "dragOffsetY"
                    duration: 130
                    easing.type: Easing.Linear
                }
                onFinished: preview.finishDragSettle()
            }
            function hitWidgetAt(px, py) {
                const pageItems = win.store.items(win.store.currentPage)
                let fgFallback = null
                let bgSelected = null
                let bgFallback = null
                for (let i = pageItems.length - 1; i >= 0; --i) {
                    const it = pageItems[i]
                    const bx = it.gx * cell, by = it.gy * cellY
                    const bw = it.gw * cell, bh = it.gh * cellY
                    if (px >= bx && px <= bx + bw && py >= by && py <= by + bh) {
                        const isBackdrop = LayoutLogic.isBackdrop(it.kind)
                        const sel = win.store.isWidgetSelected(it.wid)
                        if (!isBackdrop) {
                            if (sel) return it
                            if (!fgFallback) fgFallback = it
                        } else {
                            if (sel && !bgSelected) bgSelected = it
                            if (!bgFallback) bgFallback = it
                        }
                    }
                }
                return fgFallback || bgSelected || bgFallback
            }
            property string hoveredHandleId: ""
            property string hoveredWidgetId: ""
            property string activeHandleId: ""
            function cursorForHandle(hid) {
                switch (hid) {
                case "nw":
                case "se":
                    return Qt.SizeFDiagCursor
                case "ne":
                case "sw":
                    return Qt.SizeBDiagCursor
                case "n":
                case "s":
                    return Qt.SizeVerCursor
                case "w":
                case "e":
                    return Qt.SizeHorCursor
                default:
                    return Qt.ArrowCursor
                }
            }
            readonly property var resizeHandlesSpec: [
                { id: "nw", fx: 0, fy: 0, dx: -1, dy: -1, cursor: Qt.SizeFDiagCursor },
                { id: "ne", fx: 1, fy: 0, dx: 1, dy: -1, cursor: Qt.SizeBDiagCursor },
                { id: "sw", fx: 0, fy: 1, dx: -1, dy: 1, cursor: Qt.SizeBDiagCursor },
                { id: "se", fx: 1, fy: 1, dx: 1, dy: 1, cursor: Qt.SizeFDiagCursor },
                { id: "n",  fx: 0.5, fy: 0, dx: 0, dy: -1, cursor: Qt.SizeVerCursor },
                { id: "s",  fx: 0.5, fy: 1, dx: 0, dy: 1, cursor: Qt.SizeVerCursor },
                { id: "w",  fx: 0, fy: 0.5, dx: -1, dy: 0, cursor: Qt.SizeHorCursor },
                { id: "e",  fx: 1, fy: 0.5, dx: 1, dy: 0, cursor: Qt.SizeHorCursor }
            ]
            function hitResizeHandle(px, py) {
                if (preview.dragVisualActive || preview.dragSettling) return null
                if (win.store.selectedWidgets.length !== 1 || !win.store.selectedWidget) return null
                const w = win.store.widget(win.store.selectedWidget)
                if (!w || w.pid !== win.store.currentPage) return null
                const bx = w.gx * cell, by = w.gy * cellY
                const bw = w.gw * cell, bh = w.gh * cellY
                const outR = 9
                const inX = Math.max(2, Math.min(6, bw * 0.22))
                const inY = Math.max(2, Math.min(6, bh * 0.22))
                const edgeSpanX = Math.max(4, Math.min(12, bw * 0.26))
                const edgeSpanY = Math.max(4, Math.min(12, bh * 0.26))
                for (let i = 0; i < resizeHandlesSpec.length; ++i) {
                    const h = resizeHandlesSpec[i]
                    const cx = bx + h.fx * bw
                    const cy = by + h.fy * bh
                    const minX = h.dx < 0 ? cx - outR : (h.dx > 0 ? cx - inX : cx - edgeSpanX)
                    const maxX = h.dx > 0 ? cx + outR : (h.dx < 0 ? cx + inX : cx + edgeSpanX)
                    const minY = h.dy < 0 ? cy - outR : (h.dy > 0 ? cy - inY : cy - edgeSpanY)
                    const maxY = h.dy > 0 ? cy + outR : (h.dy < 0 ? cy + inY : cy + edgeSpanY)
                    if (px >= minX && px <= maxX && py >= minY && py <= maxY) {
                        const spec = win.store.spec(w.kind)
                        return {
                            wid: w.wid, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh,
                            minW: spec && spec.mw ? spec.mw : 1,
                            minH: spec && spec.mh ? spec.mh : 1,
                            handleId: h.id, dx: h.dx, dy: h.dy, cursor: h.cursor
                        }
                    }
                }
                return null
            }
            Canvas {
                id: dottedGridCanvas
                objectName: "canvasDottedGrid"
                anchors.fill: parent
                visible: canvasPanel.canvasGridVisible
                readonly property color lineColor: win.store.theme.border
                readonly property real step: preview.gridStep
                readonly property int cols: preview.gridCols
                readonly property int rows: preview.gridRows
                onVisibleChanged: if (visible) requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onLineColorChanged: requestPaint()
                onStepChanged: requestPaint()
                onColsChanged: requestPaint()
                onRowsChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    if (width <= 0 || height <= 0 || cols <= 0 || rows <= 0) return
                    const dx = preview.cell * step
                    const dy = preview.cellY * step
                    if (dx <= 1 || dy <= 1) return
                    const majorOnly = step >= 1
                    const inc = majorOnly ? 1 : 2
                    const isLightBg = StudioPalette.luminance(win.store.theme.bg) > 0.45
                    const dotColor = isLightBg ? Qt.darker(lineColor, 1.3) : Qt.lighter(lineColor, 1.35)
                    const vertexColor = isLightBg ? Qt.darker(lineColor, 1.35) : Qt.lighter(lineColor, 1.35)
                    ctx.lineWidth = 1
                    ctx.setLineDash([1, 5])
                    // Minor sparse dotted lines (when gridStep < 1)
                    if (!majorOnly) {
                        ctx.strokeStyle = Qt.rgba(dotColor.r, dotColor.g, dotColor.b, 0.22)
                        ctx.beginPath()
                        for (let c = 1; c < cols; c += 2) {
                            const x = Math.round(c * dx) + 0.5
                            ctx.moveTo(x, 0); ctx.lineTo(x, height)
                        }
                        for (let r = 1; r < rows; r += 2) {
                            const y = Math.round(r * dy) + 0.5
                            ctx.moveTo(0, y); ctx.lineTo(width, y)
                        }
                        ctx.stroke()
                    }
                    // Major sparse dotted lines (same 1px size, higher visibility)
                    ctx.strokeStyle = Qt.rgba(dotColor.r, dotColor.g, dotColor.b, 0.45)
                    ctx.beginPath()
                    for (let c = inc; c < cols; c += inc) {
                        const x = Math.round(c * dx) + 0.5
                        ctx.moveTo(x, 0); ctx.lineTo(x, height)
                    }
                    for (let r = inc; r < rows; r += inc) {
                        const y = Math.round(r * dy) + 0.5
                        ctx.moveTo(0, y); ctx.lineTo(width, y)
                    }
                    ctx.stroke()

                    // Brighter vertex dots at major grid intersections (no crosses)
                    ctx.setLineDash([])
                    ctx.fillStyle = Qt.rgba(vertexColor.r, vertexColor.g, vertexColor.b, 0.58)
                    for (let c = inc; c < cols; c += inc) {
                        const x = Math.round(c * dx)
                        for (let r = inc; r < rows; r += inc) {
                            const y = Math.round(r * dy)
                            ctx.fillRect(x - 0.5, y - 0.5, 2, 2)
                        }
                    }
                }
            }
            // Primary target drop shadow: borderless shaded footprint.
            Rectangle {
                id: primaryDropShadow
                objectName: "canvasDropShadow"
                z: 15
                readonly property var rectData: preview.dragVisualActive && preview.dragTargetRects.length > 0 ? preview.dragTargetRects[0] : null
                visible: !!rectData
                x: rectData ? rectData.gx * preview.cell : 0
                y: rectData ? rectData.gy * preview.cellY : 0
                width: rectData ? rectData.gw * preview.cell : 0
                height: rectData ? rectData.gh * preview.cellY : 0
                radius: 6
                color: "#59000000"
                border.width: 0
                Behavior on x { enabled: preview.dragVisualActive && !preview.suppressBlockAnim; NumberAnimation { duration: 110; easing.type: Easing.Linear } }
                Behavior on y { enabled: preview.dragVisualActive && !preview.suppressBlockAnim; NumberAnimation { duration: 110; easing.type: Easing.Linear } }
                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: win.store.theme.accent
                    opacity: 0.18
                }
            }
            // Additional target drop shadows when multi-dragging (integer model keeps items alive for linear slide).
            Repeater {
                model: preview.dragVisualActive && preview.dragTargetRects.length > 1 ? (preview.dragTargetRects.length - 1) : 0
                delegate: Rectangle {
                    required property int index
                    readonly property var rectData: (index + 1) < preview.dragTargetRects.length ? preview.dragTargetRects[index + 1] : null
                    objectName: "canvasDropShadowExtra"
                    z: 15
                    visible: !!rectData
                    x: rectData ? rectData.gx * preview.cell : 0
                    y: rectData ? rectData.gy * preview.cellY : 0
                    width: rectData ? rectData.gw * preview.cell : 0
                    height: rectData ? rectData.gh * preview.cellY : 0
                    radius: 6
                    color: "#59000000"
                    border.width: 0
                    Behavior on x { enabled: preview.dragVisualActive && !preview.suppressBlockAnim; NumberAnimation { duration: 110; easing.type: Easing.Linear } }
                    Behavior on y { enabled: preview.dragVisualActive && !preview.suppressBlockAnim; NumberAnimation { duration: 110; easing.type: Easing.Linear } }
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: win.store.theme.accent
                        opacity: 0.18
                    }
                }
            }
            Repeater {
                model:win.store.widgets
                delegate: Rectangle {
                    id:block
                    required property string wid; required property string pid; required property string kind; required property string label
                    required property string titleVAlign
                    required property string twitchAccountId
                    required property real gx; required property real gy; required property real gw; required property real gh
                    readonly property bool isSelected: win.store.selectedWidgets.indexOf(wid) >= 0
                    readonly property bool isSingleSelected: win.store.selectedWidgets.length === 1 && win.store.selectedWidget === wid
                    readonly property bool isDraggedBlock: preview.dragVisualActive && !!preview.dragMovingIds[wid]
                    readonly property bool isHovered: !isSelected && !isDraggedBlock && !preview.dragVisualActive && !preview.marqueeActive && preview.hoveredWidgetId === wid
                    readonly property var pushedPos: preview.dragVisualActive ? preview.dragPushedMap[wid] : null
                    visible:pid===win.store.currentPage
                    x: isDraggedBlock ? (gx * preview.cell + preview.dragOffsetX) : ((pushedPos ? pushedPos.gx : gx) * preview.cell)
                    y: isDraggedBlock ? (gy * preview.cellY + preview.dragOffsetY) : ((pushedPos ? pushedPos.gy : gy) * preview.cellY)
                    width:gw*preview.cell; height:gh*preview.cellY
                    opacity: isDraggedBlock ? (preview.dragSettling ? 0.85 : 0.50) : 1.0
                    Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.Linear } }
                    color:block.graphical?"transparent":win.store.theme.panel; radius:3; border.width:block.graphical?0:block.isSelected?2:1
                    border.color:block.isSelected?win.store.theme.accent:win.store.theme.border
                    clip:true; z: isDraggedBlock ? 30 : (LayoutLogic.isBackdrop(kind) ? (block.isSelected ? 2 : 1) : (block.isSelected ? 4 : 3))
                    Behavior on x {
                        enabled: preview.dragVisualActive && !block.isDraggedBlock && !preview.suppressBlockAnim
                        NumberAnimation { duration: 130; easing.type: Easing.Linear }
                    }
                    Behavior on y {
                        enabled: preview.dragVisualActive && !block.isDraggedBlock && !preview.suppressBlockAnim
                        NumberAnimation { duration: 130; easing.type: Easing.Linear }
                    }
                    readonly property var widgetSpec: win.store.spec(kind)
                    readonly property bool graphical: canvasPanel.livePreviewEnabled && !!widgetSpec
                    Loader {
                        id: livePreview
                        active: win.pagesTab && block.visible && block.graphical && win.visible
                        width:Math.max(1,block.gw*20-4); height:Math.max(1,block.gh*20-4)
                        scale:block.width/(block.gw*20); transformOrigin:Item.TopLeft
                        x:2*scale; y:2*scale
                        enabled:false
                        sourceComponent: block.kind === "audio_waveform" ? waveformPreview
                            : block.kind === "audio" ? audioMixerPreview
                            : block.kind === "music_player" ? musicPlayerPreview
                            : block.kind === "twitch_favorites" ? favoritesPreview
                            : (block.kind === "favorites" || block.kind === "video") ? mediaMirrorPreview
                            : block.kind === "chat" ? chatPreview
                            : block.kind === "twitch" ? twitchPagePreview
                            : block.kind === "system" ? systemPagePreview
                            : block.kind === "image" ? imagePreview
                            : block.kind === "stream_status" ? streamStatusPreview
                            : block.kind === "group_frame" ? groupFramePreview
                            : block.kind === "obs_scene" ? obsScenePreview
                            : block.kind === "obs_scene_grid" ? obsSceneGridPreview
                            : ObsSource.isSourceKind(block.kind) ? obsSourcePreview
                            : ObsFilter.isFilterKind(block.kind) ? obsFilterPreview
                            : block.kind === "obs_macro" ? obsMacroPreview
                            : block.kind === "plugin_action" ? pluginActionPreview
                            : block.kind === "streamdeck_pad" ? streamDeckPadPreview
                            : block.kind === "camera_control" ? cameraControlPreview
                            : block.kind === "camera_image" ? cameraImagePreview
                            : block.kind === "weather" ? weatherPreview
                            : block.widgetSpec && block.widgetSpec.media ? mediaPreview
                            : block.widgetSpec && block.widgetSpec.summary ? summaryPreview
                            : block.widgetSpec && block.widgetSpec.monitor ? metricPreview
                            : basicMetricPreview
                    }
                    Component {
                        id:pluginActionPreview
                        PluginActionWidget {
                            theme:win.store.theme; store:win.store; service:win.service; widgetId:block.wid; title:block.label; preview:true; i18n:canvasPanel.i18n
                        }
                    }
                    Component {
                        id:streamDeckPadPreview
                        StreamDeckPadWidget {
                            theme:win.store.theme; store:win.store; service:win.service; widgetId:block.wid; title:block.label; preview:true; i18n:canvasPanel.i18n
                        }
                    }
                    Component {
                        id:cameraControlPreview
                        CameraControlWidget {
                            theme:win.store.theme; store:win.store; service:win.service; widgetId:block.wid; title:block.label; preview:true; activePage:false; i18n:canvasPanel.i18n
                        }
                    }
                    Component {
                        id:cameraImagePreview
                        CameraImageWidget {
                            theme:win.store.theme; store:win.store; service:win.service; widgetId:block.wid; title:block.label; preview:true; i18n:canvasPanel.i18n
                        }
                    }
                    Component {
                        id:weatherPreview
                        WeatherWidget {
                            theme:win.store.theme; store:win.store; service:win.service; widgetId:block.wid; title:block.label; preview:true; activePage:false; i18n:canvasPanel.i18n
                        }
                    }
                    Component {
                        id:groupFramePreview
                        GroupFrameWidget {
                            theme:win.store.theme; label:block.label; titleVAlign:block.titleVAlign; preview:true
                            preferencesJson:{win.store.revision;return GroupFrame.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:streamStatusPreview
                        StreamStatusWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label; obs:win.service.obs; preview:false
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:obsScenePreview
                        ObsSceneWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label; titleVAlign:block.titleVAlign
                            obs:win.service.obs; obsBusy:win.service.obsBusy; obsError:win.service.obsCommandError; preview:false
                            preferencesJson:{win.store.revision;return ObsScene.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsSceneGridPreview
                        ObsSceneGridWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label
                            obs:win.service.obs; obsBusy:win.service.obsBusy; obsError:win.service.obsCommandError; preview:false
                            preferencesJson:{win.store.revision;return ObsSceneGrid.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsSourcePreview
                        ObsSourceWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label; titleVAlign:block.titleVAlign
                            obs:win.service.obs; obsBusy:win.service.obsBusy; obsError:win.service.obsCommandError; preview:false
                            actionMode:ObsSource.actionModeFor(block.kind)
                            preferencesJson:{win.store.revision;return ObsSource.effective(win.store,block.wid,block.kind)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsFilterPreview
                        ObsFilterWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label; titleVAlign:block.titleVAlign
                            obs:win.service.obs; obsBusy:win.service.obsBusy; obsError:win.service.obsCommandError; preview:false
                            actionMode:ObsFilter.actionModeFor(block.kind)
                            preferencesJson:{win.store.revision;return ObsFilter.effective(win.store,block.wid,block.kind)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsMacroPreview
                        ObsMacroWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; widgetId:block.wid; label:block.label; titleVAlign:block.titleVAlign
                            obs:win.service.obs; obsBusy:win.service.obsBusy; obsMacro:win.service.obsMacro; preview:false
                            preferencesJson:{win.store.revision;return ObsMacro.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:waveformPreview
                        Wave.AudioWaveformWidget {
                            theme:win.store.theme; label:block.label; i18n:canvasPanel.i18n
                            audioNodes:win.service.audioNodes; peakBroker:win.service.audioPeakBroker || null
                            preview:false; readOnlyLive:true; activePage:canvasPanel.livePreviewActive
                            preferencesJson:{win.store.revision;let w=win.store.widget(block.wid);return w?Waveform.effective(win.store,w.wid,w.waveformPrefs):"{}"}
                        }
                    }
                    Component {
                        id:audioMixerPreview
                        AudioMixer {
                            theme:win.store.theme; i18n:canvasPanel.i18n
                            nodes:win.service.audioNodes; keyFor:win.service.audioKey
                            hiddenJson:{win.store.revision;let w=win.store.widget(block.wid);return w&&w.hiddenJson?w.hiddenJson:"[]"}
                            selectionJson:{win.store.revision;let w=win.store.widget(block.wid);return w&&w.audioSelectionJson?w.audioSelectionJson:""}
                            orderJson:{win.store.revision;let w=win.store.widget(block.wid);return w&&w.audioOrderJson?w.audioOrderJson:"[]"}
                            showInputs:{win.store.revision;let w=win.store.widget(block.wid);return w?w.showInputs!==false:true}
                            showOutputs:{win.store.revision;let w=win.store.widget(block.wid);return w?w.showOutputs!==false:true}
                            showApps:{win.store.revision;let w=win.store.widget(block.wid);return w?w.showApps!==false:true}
                            peakActive:canvasPanel.livePreviewActive; peakBroker:win.service.audioPeakBroker || null
                        }
                    }
                    Component {
                        id:musicPlayerPreview
                        MusicPlayerWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label; widgetId:block.wid
                            musicService:win.service.musicService; folderPath:block.path || ""
                            libraryRevision:win.store.musicLibraryRevision
                            preview:false; activePage:canvasPanel.livePreviewActive
                            preferencesJson:{win.store.revision;return MusicPlayer.effective(win.store,block.wid)}
                        }
                    }
                    Component {
                        id:favoritesPreview
                        TwitchFavoritesWidget {
                            favorites: {
                                if (win.service && win.service.twitchAccount) win.service.twitchAccount.revision
                                return win.service && typeof win.service.favoritesForAccount === "function"
                                    ? win.service.favoritesForAccount(block.twitchAccountId)
                                    : win.service.twitchFavorites
                            }
                            twitchAccount: win.service.twitchAccount
                            twitchAccountId: block.twitchAccountId
                            theme:win.store.theme; i18n:canvasPanel.i18n; label:block.label; preview:true
                            preferencesJson:{win.store.revision;let w=win.store.widget(block.wid);return w?w.favoritePrefs:"{}"}
                        }
                    }
                    Component {
                        id:mediaMirrorPreview
                        StudioMediaMirrorPreview {
                            theme:win.store.theme; kind:block.kind; service:win.service; i18n:canvasPanel.i18n
                            label:block.label || ""; path:block.path || ""; twitchAccountId:block.twitchAccountId || ""
                        }
                    }
                    Component {
                        id:chatPreview
                        ChatWidget {
                            theme:win.store.theme; i18n:canvasPanel.i18n
                            messages:win.service.chatModel; channel:win.service.chatChannel; status:win.service.chatStatus
                        }
                    }
                    Component {
                        id:twitchPagePreview
                        TwitchPage {
                            theme:win.store.theme; i18n:canvasPanel.i18n
                            streamData:canvasPanel.previewStreamFor(block.twitchAccountId)
                            chatModel:win.service.chatModel; chatChannel:win.service.chatChannel; chatStatus:win.service.chatStatus
                        }
                    }
                    Component {
                        id:systemPagePreview
                        SystemPage {
                            theme:win.store.theme; i18n:canvasPanel.i18n
                            metrics:win.service.metrics; history:win.service.cpuHistory
                        }
                    }
                    Component {
                        id:imagePreview
                        Rectangle {
                            id: imgPreviewTile
                            color:Tokens.widgetFill(win.store.theme, win.store.theme.panel, false)
                            border.color:win.store.theme.border
                            border.width:Tokens.widgetBorder(win.store.theme, 1, false)
                            radius:Tokens.familyRadius(win.store.theme, "widgetShape", Tokens.widgetRadius, width, height)
                            clip:true
                            Design.EdgeRoundedClip {
                                anchors.fill:parent
                                anchors.margins:imgPreviewTile.border.width > 0 ? Math.max(1, imgPreviewTile.border.width) : 0
                                radius:Math.max(0, imgPreviewTile.radius - (imgPreviewTile.border.width > 0 ? Math.max(1, imgPreviewTile.border.width) : 0))
                                Image {
                                    id: previewPhoto
                                    anchors.fill:parent; anchors.margins:3
                                    source: {
                                        const p = block.path || ""
                                        return p.startsWith("/") ? "file://" + p : p.startsWith("file://") ? p : ""
                                    }
                                    sourceSize: Qt.size(640, 360)
                                    fillMode:Image.PreserveAspectFit; asynchronous:true; smooth:true
                                }
                            }
                            Text {
                                anchors.centerIn:parent; width:parent.width-8; horizontalAlignment:Text.AlignHCenter; wrapMode:Text.Wrap
                                visible:previewPhoto.status!==Image.Ready
                                text:canvasPanel.tr("widget.image.empty", null, "Choisis une image locale dans Studio")
                                color:win.store.theme.muted; font.pixelSize:12
                            }
                        }
                    }
                    Component {
                        id:mediaPreview
                        MediaWidget {
                            theme:win.store.theme; media:win.service.mediaService; i18n:canvasPanel.i18n; kind:block.kind; label:block.label; preview:false
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:basicMetricPreview
                        MetricWidget {
                            property var values:canvasPanel.previewMetricData(block.kind, block.label, block.twitchAccountId)
                            theme:win.store.theme
                            label:block.kind==="text"?"":block.label||values[0]
                            value:values[1]; detail:values[2]; fraction:values[3]
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                            titleVAlign:block.titleVAlign
                            showTitle:{win.store.revision;let w=win.store.widget(block.wid);return w?w.showTitle!==false:true}
                            history:block.kind==="cpu"&&win.service?win.service.cpuHistory:[]
                        }
                    }
                    Component {
                        id:metricPreview
                        MonitorWidget {
                            theme:win.store.theme; service:win.service; i18n:canvasPanel.i18n; spec:block.widgetSpec
                            options:{win.store.revision;return win.store.monitorOptionsFor(block.wid)}
                            customTitle:block.label
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                            demoValue: win.store.monitorSimulationPreview && win.store.monitorSimulationPreview.wid === block.wid ? win.store.monitorSimulationPreview.value : null
                        }
                    }
                    Component {
                        id:summaryPreview
                        MonitorSummary {
                            theme:win.store.theme; service:win.service; i18n:canvasPanel.i18n; spec:block.widgetSpec
                            options:{win.store.revision;return win.store.monitorOptionsFor(block.wid)}
                            customTitle:block.label
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Text {
                        visible:!block.graphical
                        anchors.fill:parent; anchors.margins:5; text:block.label||canvasPanel.widgetLabel(block.kind)
                        color:win.store.theme.text; font.pixelSize:13; fontSizeMode:Text.Fit; minimumPixelSize:7
                        wrapMode:Text.Wrap
                        verticalAlignment: block.titleVAlign === "top" ? Text.AlignTop : block.titleVAlign === "bottom" ? Text.AlignBottom : Text.AlignVCenter
                        horizontalAlignment:Text.AlignHCenter; textFormat:Text.PlainText
                    }
                    Rectangle {
                        anchors.fill: parent
                        readonly property color accentTint: canvasPanel.editorColors.accent
                        readonly property bool lightSurface: StudioPalette.luminance(win.store.theme.bg) > 0.45
                        color: block.isSelected
                            ? Qt.rgba(accentTint.r, accentTint.g, accentTint.b, 0.12)
                            : block.isHovered
                                ? (lightSurface ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.06))
                                : "transparent"
                        radius: 3
                        border.width: block.isSelected ? 2 : (block.isHovered ? 1.5 : 0)
                        border.color: block.isSelected
                            ? accentTint
                            : Qt.rgba(accentTint.r, accentTint.g, accentTint.b, 0.68)
                        Behavior on color { ColorAnimation { duration: 110 } }
                        Behavior on border.color { ColorAnimation { duration: 110 } }
                    }
                }
            }
            // Translucent rubber-band selection rectangle with bright borders.
            Rectangle {
                id: marqueeRect
                objectName: "studioMarqueeRect"
                visible: preview.marqueeActive && preview.marqueeW > 0 && preview.marqueeH > 0
                z: 50
                x: preview.marqueeX
                y: preview.marqueeY
                width: preview.marqueeW
                height: preview.marqueeH
                radius: 3
                readonly property color accentTint: win.store.theme.accent
                color: Qt.rgba(accentTint.r, accentTint.g, accentTint.b, 0.18)
                border.width: 2
                border.color: Qt.lighter(accentTint, 1.38)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 2
                    color: "transparent"
                    border.width: 1
                    border.color: "#73ffffff"
                }
            }
        }
            // Border-centered interactive resize handles rendered above `canvasMouse` (passive
            // HoverHandler sets Wayland/Qt directional cursor directly without stealing clicks),
            // outside `preview`'s clip so edge handles are never clipped, and hidden while dragging.
            Item {
                id: selectionHandlesLayer
                objectName: "studioSelectionHandlesLayer"
                z: 45
                readonly property var selectedItem: {
                    win.store.revision
                    if (win.store.selectedWidgets.length !== 1 || !win.store.selectedWidget) return null
                    const w = win.store.widget(win.store.selectedWidget)
                    if (!w || w.pid !== win.store.currentPage) return null
                    return { wid: w.wid, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh }
                }
                visible: !!selectedItem && !preview.dragVisualActive && !preview.dragSettling
                x: selectedItem ? preview.x + selectedItem.gx * preview.cell : 0
                y: selectedItem ? preview.y + selectedItem.gy * preview.cellY : 0
                width: selectedItem ? selectedItem.gw * preview.cell : 0
                height: selectedItem ? selectedItem.gh * preview.cellY : 0

                Repeater {
                    model: selectionHandlesLayer.visible ? preview.resizeHandlesSpec : []
                    delegate: Item {
                        id: handleItem
                        required property var modelData
                        readonly property bool isCorner: modelData.dx !== 0 && modelData.dy !== 0
                        readonly property bool isHorizEdge: modelData.dx === 0 && modelData.dy !== 0
                        readonly property bool isHovered: handleHover.hovered || preview.hoveredHandleId === modelData.id
                        readonly property bool isActive: preview.activeHandleId === modelData.id
                        readonly property bool highlighted: isHovered || isActive
                        readonly property int visualW: Math.round(isCorner ? 9 : (isHorizEdge ? Math.min(16, Math.max(9, selectionHandlesLayer.width * 0.28)) : 7))
                        readonly property int visualH: Math.round(isCorner ? 9 : (isHorizEdge ? 7 : Math.min(16, Math.max(9, selectionHandlesLayer.height * 0.28))))
                        readonly property int hitW: Math.max(18, visualW + 8)
                        readonly property int hitH: Math.max(18, visualH + 8)
                        objectName: "canvasResizeHandle_" + modelData.id
                        width: hitW
                        height: hitH
                        x: Math.round(modelData.fx * selectionHandlesLayer.width - width / 2)
                        y: Math.round(modelData.fy * selectionHandlesLayer.height - height / 2)
                        z: highlighted ? 10 : (isCorner ? 4 : 2)

                        // Native per-handle HoverHandler updates the Wayland cursor reliably on hover.
                        HoverHandler {
                            id: handleHover
                            cursorShape: preview.cursorForHandle(handleItem.modelData.id)
                            onHoveredChanged: {
                                if (hovered) {
                                    preview.hoveredHandleId = handleItem.modelData.id
                                } else if (preview.hoveredHandleId === handleItem.modelData.id && preview.activeHandleId !== handleItem.modelData.id) {
                                    preview.hoveredHandleId = ""
                                }
                            }
                        }

                        Item {
                            anchors.centerIn: parent
                            width: handleItem.visualW
                            height: handleItem.visualH
                            scale: handleItem.isActive ? 1.32 : handleItem.isHovered ? 1.24 : 1.0
                            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                            // Soft accent glow halo on hover/active
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width + 8
                                height: parent.height + 8
                                radius: Math.round(Math.min(width, height) / 2)
                                color: canvasPanel.editorColors.accent
                                opacity: handleItem.isActive ? 0.36 : handleItem.isHovered ? 0.28 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            }

                            // Crisp border-centered handle body
                            Rectangle {
                                anchors.fill: parent
                                radius: handleItem.isCorner ? 3 : Math.round(Math.min(width, height) / 2)
                                color: handleItem.highlighted ? canvasPanel.editorColors.accent : "#ffffff"
                                border.width: 2
                                border.color: handleItem.highlighted ? "#ffffff" : canvasPanel.editorColors.accent
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on border.color { ColorAnimation { duration: 110 } }
                            }
                        }
                    }
                }
            }
            // Unified canvas mouse handler: extends 8 px beyond `preview` so border-centered
            // handles on canvas edges stay fully hoverable and draggable.
            MouseArea {
                id: canvasMouse
                objectName: "studioCanvasMouse"
                readonly property real pad: 8
                x: preview.x - pad
                y: preview.y - pad
                width: preview.width + pad * 2
                height: preview.height + pad * 2
                z: 40
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                preventStealing: true
                property string mode: "" // "drag", "resize", "marquee", "modifier"
                property point origin: Qt.point(0, 0)
                property string targetWid: ""
                property real ox: 0; property real oy: 0; property real ow: 0; property real oh: 0
                property int resizeDx: 0; property int resizeDy: 0
                property real resizeMinW: 1; property real resizeMinH: 1
                property int activeResizeCursor: Qt.SizeFDiagCursor
                property bool multiDrag: false
                property bool didMove: false
                property var groupOrigins: []
                property bool additive: false
                property var baseSelection: []
                property int hoverCursor: Qt.ArrowCursor

                cursorShape: mode === "resize" ? preview.cursorForHandle(preview.activeHandleId)
                    : mode === "drag" ? Qt.SizeAllCursor
                    : mode === "marquee" ? Qt.CrossCursor
                    : preview.hoveredHandleId.length > 0 ? preview.cursorForHandle(preview.hoveredHandleId)
                    : hoverCursor

                Keys.onPressed: event => {
                    if (!canvasMouse.activeFocus || canvasMouse.pressed) return
                    if (win.clipboardKey(event)) return
                    if (win.nudgeKey(event)) return
                    if (win.store.selectedWidgets.length > 1)
                        win.deleteKey(event, "widgets", win.store.selectedWidgets)
                    else if (win.store.selectedWidget)
                        win.deleteKey(event, "widget", win.store.selectedWidget)
                }

                function updateMarquee(px, py) {
                    const cx = Math.max(0, Math.min(preview.width, px))
                    const cy = Math.max(0, Math.min(preview.height, py))
                    const rx = Math.min(origin.x, cx)
                    const ry = Math.min(origin.y, cy)
                    const rw = Math.abs(cx - origin.x)
                    const rh = Math.abs(cy - origin.y)
                    preview.marqueeX = rx
                    preview.marqueeY = ry
                    preview.marqueeW = rw
                    preview.marqueeH = rh
                    const hits = additive ? baseSelection.slice() : []
                    const pageItems = win.store.items(win.store.currentPage)
                    for (const it of pageItems) {
                        const bx = it.gx * preview.cell
                        const by = it.gy * preview.cellY
                        const bw = it.gw * preview.cell
                        const bh = it.gh * preview.cellY
                        if (bx < rx + rw && bx + bw > rx && by < ry + rh && by + bh > ry) {
                            if (hits.indexOf(it.wid) < 0) hits.push(it.wid)
                        }
                    }
                    win.store.setWidgetSelection(hits)
                }

                onExited: {
                    if (!pressed) {
                        preview.hoveredHandleId = ""
                        preview.hoveredWidgetId = ""
                        hoverCursor = Qt.ArrowCursor
                    }
                }

                onPressed: mouse => {
                    canvasMouse.forceActiveFocus()
                    preview.hoveredWidgetId = ""
                    if (preview.dragSettling) {
                        canvasSettleAnim.stop()
                        preview.finishDragSettle()
                    }
                    const px = mouse.x - pad
                    const py = mouse.y - pad
                    origin = Qt.point(px, py)
                    didMove = false
                    multiDrag = false
                    groupOrigins = []
                    targetWid = ""

                    const resizeHit = preview.hitResizeHandle(px, py)
                    if (resizeHit && !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) {
                        mode = "resize"
                        targetWid = resizeHit.wid
                        ox = resizeHit.gx; oy = resizeHit.gy; ow = resizeHit.gw; oh = resizeHit.gh
                        resizeDx = resizeHit.dx; resizeDy = resizeHit.dy
                        resizeMinW = resizeHit.minW; resizeMinH = resizeHit.minH
                        activeResizeCursor = resizeHit.cursor
                        preview.activeHandleId = resizeHit.handleId
                        preview.hoveredHandleId = resizeHit.handleId
                        return
                    }

                    preview.hoveredHandleId = ""
                    preview.activeHandleId = ""

                    const hit = preview.hitWidgetAt(px, py)
                    if (hit) {
                        const ctrlHeld = !!(mouse.modifiers & Qt.ControlModifier)
                        const shiftHeld = !!(mouse.modifiers & Qt.ShiftModifier)
                        if (shiftHeld) {
                            mode = "modifier"
                            win.store.selectWidgetRange(hit.wid)
                            return
                        }
                        if (ctrlHeld) {
                            mode = "modifier"
                            win.store.toggleWidgetSelection(hit.wid)
                            return
                        }
                        mode = "drag"
                        targetWid = hit.wid
                        ox = hit.gx; oy = hit.gy; ow = hit.gw; oh = hit.gh
                        if (win.store.isWidgetSelected(hit.wid) && win.store.selectedWidgets.length > 1) {
                            multiDrag = true
                            groupOrigins = win.store.selectedWidgets.map(id => {
                                const w = win.store.widget(id)
                                return w ? {wid: w.wid, kind: w.kind, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh} : null
                            }).filter(x => !!x)
                        } else {
                            win.store.selectWidget(hit.wid)
                            groupOrigins = [{wid: hit.wid, kind: hit.kind, gx: hit.gx, gy: hit.gy, gw: hit.gw, gh: hit.gh}]
                        }
                        return
                    }

                    mode = "marquee"
                    origin = Qt.point(Math.max(0, Math.min(preview.width, px)), Math.max(0, Math.min(preview.height, py)))
                    additive = !!(mouse.modifiers & Qt.ControlModifier)
                    baseSelection = additive ? win.store.selectedWidgets.slice() : []
                    preview.marqueeActive = false
                    preview.marqueeX = origin.x
                    preview.marqueeY = origin.y
                    preview.marqueeW = 0
                    preview.marqueeH = 0
                }

                onPositionChanged: mouse => {
                    const px = mouse.x - pad
                    const py = mouse.y - pad
                    if (!pressed) {
                        const rHit = preview.hitResizeHandle(px, py)
                        if (rHit) {
                            preview.hoveredHandleId = rHit.handleId
                            preview.hoveredWidgetId = rHit.wid || ""
                            hoverCursor = rHit.cursor
                        } else {
                            preview.hoveredHandleId = ""
                            const wHit = preview.hitWidgetAt(px, py)
                            preview.hoveredWidgetId = wHit ? wHit.wid : ""
                            hoverCursor = wHit ? Qt.SizeAllCursor : Qt.ArrowCursor
                        }
                        return
                    }
                    const pxDx = px - origin.x
                    const pxDy = py - origin.y
                    if (mode === "drag") {
                        if (!didMove && (Math.abs(pxDx) >= 3 || Math.abs(pxDy) >= 3)) {
                            didMove = true
                            if (groupOrigins.length > 0)
                                preview.beginDragVisual(groupOrigins)
                        }
                        if (!didMove) return
                        preview.updateDragVisual(pxDx, pxDy)
                    } else if (mode === "resize") {
                        didMove = true
                        const deltaCols = pxDx / preview.cell
                        const deltaRows = pxDy / preview.cellY
                        let newX = ox, newY = oy, newW = ow, newH = oh
                        if (resizeDx > 0) {
                            newW = Math.max(resizeMinW, LayoutLogic.roundGrid(ow + deltaCols, preview.snapStep))
                        } else if (resizeDx < 0) {
                            const rightEdge = ox + ow
                            const rawX = Math.max(0, LayoutLogic.roundGrid(ox + deltaCols, preview.snapStep))
                            newX = Math.min(rightEdge - resizeMinW, rawX)
                            newW = rightEdge - newX
                        }
                        if (resizeDy > 0) {
                            newH = Math.max(resizeMinH, LayoutLogic.roundGrid(oh + deltaRows, preview.snapStep))
                        } else if (resizeDy < 0) {
                            const bottomEdge = oy + oh
                            const rawY = Math.max(0, LayoutLogic.roundGrid(oy + deltaRows, preview.snapStep))
                            newY = Math.min(bottomEdge - resizeMinH, rawY)
                            newH = bottomEdge - newY
                        }
                        win.store.setGeometry(targetWid, newX, newY, newW, newH, false)
                    } else if (mode === "marquee") {
                        if (!preview.marqueeActive && (pxDx * pxDx + pxDy * pxDy >= 16))
                            preview.marqueeActive = true
                        if (preview.marqueeActive) updateMarquee(px, py)
                    }
                }

                onReleased: {
                    if (mode === "drag") {
                        if (multiDrag && !didMove && targetWid) {
                            preview.resetDragVisual()
                            win.store.selectWidget(targetWid)
                        } else if (didMove && preview.dragVisualActive) {
                            preview.startDragSettle()
                        } else {
                            preview.resetDragVisual()
                        }
                    } else if (mode === "resize") {
                        if (didMove) win.store.save()
                    } else if (mode === "marquee") {
                        if (!preview.marqueeActive && !additive) win.store.clearSelection()
                        preview.marqueeActive = false
                    }
                    preview.activeHandleId = ""
                    mode = ""
                    multiDrag = false
                    groupOrigins = []
                    targetWid = ""
                }

                onCanceled: {
                    if (mode === "drag" && didMove && preview.dragVisualActive) preview.startDragSettle()
                    else if (mode === "resize" && didMove) win.store.save()
                    else preview.resetDragVisual()
                    preview.marqueeActive = false
                    preview.activeHandleId = ""
                    preview.hoveredHandleId = ""
                    mode = ""
                    multiDrag = false
                    groupOrigins = []
                    targetWid = ""
                }
            }
                    }
                }

                // Centered empty-page invitation when the current Deck page has no widgets yet.
                Item {
                    id: emptyPageOverlay
                    objectName: "canvasEmptyPageOverlay"
                    visible: win.store.ready && win.store.pages.count > 0 && canvasPanel.currentPageWidgetCount === 0
                    anchors.centerIn: parent
                    width: Math.min(340, parent.width - 32)
                    height: emptyPageCol.implicitHeight + 32
                    z: 30

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: canvasPanel.editorColors.panel
                        border.width: 1
                        border.color: canvasPanel.editorColors.border
                        opacity: 0.94
                    }

                    ColumnLayout {
                        id: emptyPageCol
                        anchors { centerIn: parent; margins: 16 }
                        width: parent.width - 32
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: canvasPanel.tr("studio.gallery.emptyPageTitle", null, "Cette page est vide")
                            font.pixelSize: 15
                            font.bold: true
                            color: canvasPanel.editorColors.text
                            textFormat: Text.PlainText
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: canvasPanel.tr("studio.gallery.emptyPageHint", null, "Ouvrez la galerie pour poser des widgets essentiels ou des sondes configurables.")
                            font.pixelSize: 12
                            color: canvasPanel.editorColors.muted
                            textFormat: Text.PlainText
                        }

                        Button {
                            id: emptyAddBtn
                            objectName: "emptyPageAddWidgetButton"
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 4
                            Layout.preferredHeight: 36
                            leftPadding: 16
                            rightPadding: 16
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: canvasPanel.openWidgetGallery("essentials")

                            background: Rectangle {
                                radius: 9
                                color: emptyAddBtn.down ? canvasPanel.editorColors.pressed
                                    : emptyAddBtn.hovered ? Qt.lighter(canvasPanel.editorColors.accent, 1.08)
                                    : canvasPanel.editorColors.accent
                            }
                            contentItem: Text {
                                text: "+ " + canvasPanel.tr("studio.gallery.addWidgetButton", null, "Ajouter un widget")
                                font.pixelSize: 13
                                font.bold: true
                                color: canvasPanel.editorColors.onAccent
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }

    Shortcut {
        sequence: "Ctrl+K"
        enabled: !!(win && win.visible && win.pagesTab && !canvasPanel.editingPageTitle && win.store && win.store.ready)
        onActivated: canvasPanel.openWidgetGallery("")
    }

    StudioWidgetGalleryDialog {
        id: widgetGalleryDialog
        catalog: canvasPanel.effectiveCatalog
        monitorCapabilities: canvasPanel.win && canvasPanel.win.service && canvasPanel.win.service.monitorCapabilities ? canvasPanel.win.service.monitorCapabilities : ({})
        pageKindCounts: canvasPanel.pageKindCounts
        i18n: canvasPanel.i18n
        popupZoom: canvasPanel.win && canvasPanel.win.uiScale ? canvasPanel.win.uiScale : 1.0
        themePalette: canvasPanel.editorColors
        showAllProbes: !!(canvasPanel.win && canvasPanel.win.galleryShowAllProbes)
        onShowAllProbesChangedByUser: function(showAll) {
            if (canvasPanel.win && typeof canvasPanel.win.galleryShowAllProbes === "boolean")
                canvasPanel.win.galleryShowAllProbes = !!showAll
        }
        onWidgetChosen: function(kind, keepOpen) {
            canvasPanel.addCatalogWidget(kind)
        }
    }
}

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
    readonly property int collapsedCatalogHeight: 38
    readonly property int expandedRailWidth: 178
    readonly property int collapsedRailWidth: 48
    readonly property int railScrollBarWidth: 4
    readonly property int railScrollGutter: 8
    readonly property int catalogScrollBarWidth: 5
    readonly property int catalogScrollGutter: 10
    readonly property string catalogSearchText: catalogSearchField ? catalogSearchField.text : ""
    readonly property bool catalogSearchActive: catalogSearchText.trim().length > 0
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
            const grp = (catLow.indexOf("obs") >= 0 || svcs.indexOf("obs") >= 0) ? "OBS" : "Utilitaires"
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
        return CatalogLogic.buildRailEntries(effectiveCatalog, catalogSearchText, i18n)
    }
    readonly property var catalogSections: {
        void(localeTag)
        return CatalogLogic.buildSections(effectiveCatalog, selectedCategoryId, catalogSearchText, i18n)
    }
    readonly property int catalogTotalCount: railModel && railModel.all ? railModel.all.count : 0
    readonly property int catalogVisibleCount: {
        let total = 0
        for (let i = 0; i < catalogSections.length; ++i)
            total += catalogSections[i].items.length
        return total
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
    function toggleCatalogCollapsed() {
        const next = !catalogCollapsed
        catalogCollapsed = next
        if (win && typeof win.catalogCollapsed === "boolean")
            win.catalogCollapsed = next
        if (!next) syncCanvasSplitHeight()
    }
    function toggleCatalogRailCollapsed() {
        const next = !catalogRailCollapsed
        catalogRailCollapsed = next
        if (win && typeof win.catalogRailCollapsed === "boolean")
            win.catalogRailCollapsed = next
    }
    function setCatalogCompactMode(compact) {
        const next = !!compact
        catalogCompactMode = next
        if (win && typeof win.catalogCompactMode === "boolean")
            win.catalogCompactMode = next
    }
    function syncCanvasSplitHeight() {
        if (!canvasCatalogSplit || canvasCatalogSplit.height <= 0 || catalogCollapsed) return
        const maxCanvasH = Math.max(120, Math.min(canvasCatalogSplit.height - 150, previewSlot.maxFrameHeight))
        previewSlot.SplitView.preferredHeight = Math.max(120, Math.min(maxCanvasH, Math.round(canvasCatalogSplit.height * canvasSplitRatio)))
    }
    function selectCatalogCategory(catId) {
        selectedCategoryId = catId || ""
        if (catalogScroll && catalogScroll.contentItem)
            catalogScroll.contentItem.contentY = 0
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
        ToolTip {
            id: toolTip
            visible: toolBtn.hovered && toolBtn.tip.length > 0
            delay: 300
            text: toolBtn.tip
            background: Rectangle {
                color: canvasPanel.editorColors.panel
                border.width: 1
                border.color: canvasPanel.editorColors.border
                radius: 5
            }
            contentItem: Text {
                text: toolTip.text
                color: canvasPanel.editorColors.text
                font.pixelSize: 11
                textFormat: Text.PlainText
            }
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
        ToolTip {
            id: chipTip
            visible: sizeChip.hovered && sizeChip.tip.length > 0
            delay: 300
            text: sizeChip.tip
            background: Rectangle {
                color: canvasPanel.editorColors.panel
                border.width: 1
                border.color: canvasPanel.editorColors.border
                radius: 5
            }
            contentItem: Text {
                text: chipTip.text
                color: canvasPanel.editorColors.text
                font.pixelSize: 11
                textFormat: Text.PlainText
            }
        }
    }

    component CatalogRailButton: Button {
        id: railBtn
        required property var entry
        property bool selected: false
        property bool iconOnly: false
        property bool searchActive: false
        readonly property int displayCount: searchActive ? entry.matchCount : entry.count
        readonly property bool dimmed: searchActive && displayCount === 0 && !selected
        readonly property color glyphColor: selected ? canvasPanel.editorColors.accentText
            : hovered ? canvasPanel.editorColors.text
            : canvasPanel.editorColors.muted

        objectName: "catalogRailItem_" + (entry.id ? entry.id : "all")
        Layout.fillWidth: true
        implicitHeight: 28
        leftPadding: iconOnly ? 0 : 10
        rightPadding: iconOnly ? 0 : 7
        topPadding: 0
        bottomPadding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: dimmed ? 0.42 : 1.0
        Accessible.name: entry.label + " (" + displayCount + ")"
        onClicked: canvasPanel.selectCatalogCategory(entry.id)

        background: StudioControlBackground {
            owner: railBtn
            ink: canvasPanel.editorColors
            flat: true
            selected: railBtn.selected
        }

        contentItem: Item {
            RowLayout {
                anchors.fill: parent
                spacing: 6
                visible: !railBtn.iconOnly

                Item {
                    Layout.preferredWidth: 15
                    Layout.preferredHeight: 15
                    Layout.alignment: Qt.AlignVCenter
                    Image {
                        anchors.fill: parent
                        source: railBtn.entry.icon ? Qt.resolvedUrl(railBtn.entry.icon) : ""
                        sourceSize: Qt.size(28, 28)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        opacity: railBtn.entry.brand ? 1.0 : 0.9
                        layer.enabled: !railBtn.entry.brand
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: railBtn.glyphColor
                            autoPaddingEnabled: false
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: railBtn.entry.label
                    font.pixelSize: 12
                    font.bold: railBtn.selected
                    color: railBtn.selected ? canvasPanel.editorColors.accentText
                        : railBtn.hovered ? canvasPanel.editorColors.text
                        : canvasPanel.editorColors.text
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                }

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: Math.max(20, countText.implicitWidth + 8)
                    implicitHeight: 16
                    radius: 8
                    color: railBtn.selected ? canvasPanel.editorColors.bg : canvasPanel.editorColors.surface
                    border.width: railBtn.selected ? 1 : 0
                    border.color: canvasPanel.editorColors.accent

                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: String(railBtn.displayCount)
                        font.pixelSize: 10
                        font.bold: railBtn.selected
                        color: railBtn.selected ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.muted
                        textFormat: Text.PlainText
                    }
                }
            }

            Image {
                visible: railBtn.iconOnly
                anchors.centerIn: parent
                width: 16
                height: 16
                source: railBtn.entry.icon ? Qt.resolvedUrl(railBtn.entry.icon) : ""
                sourceSize: Qt.size(30, 30)
                fillMode: Image.PreserveAspectFit
                smooth: true
                opacity: railBtn.entry.brand ? 1.0 : 0.92
                layer.enabled: !railBtn.entry.brand
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: railBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }

        ToolTip {
            id: railTip
            visible: railBtn.hovered && railBtn.iconOnly
            delay: 120
            x: railBtn.width + 6
            y: Math.round((railBtn.height - height) / 2)
            padding: 0
            text: railBtn.entry.label + "  ·  " + railBtn.displayCount
            background: Rectangle {
                color: canvasPanel.editorColors.surface
                border.width: 2
                border.color: canvasPanel.editorColors.accent
                radius: 6
            }
            contentItem: Text {
                leftPadding: 10
                rightPadding: 10
                topPadding: 6
                bottomPadding: 6
                text: railTip.text
                color: canvasPanel.editorColors.text
                font.pixelSize: 12
                font.bold: true
                textFormat: Text.PlainText
            }
        }
    }

    component CatalogWidgetCard: Button {
        id: catalogCard
        required property var spec
        property bool singleCategory: false
        property bool compact: false
        property int pageCount: 0
        readonly property var meta: {
            void(canvasPanel.localeTag)
            return CatalogLogic.describeWidget(spec, singleCategory, canvasPanel.i18n)
        }
        readonly property bool onPage: pageCount > 0

        property int fixedWidth: 168
        objectName: "catalogCard_" + spec.kind
        Layout.fillWidth: false
        Layout.preferredWidth: fixedWidth
        Layout.minimumWidth: fixedWidth
        Layout.maximumWidth: fixedWidth
        Layout.preferredHeight: compact ? 36 : 86
        implicitWidth: fixedWidth
        implicitHeight: compact ? 36 : 86
        padding: compact ? 6 : 10
        hoverEnabled: true
        Accessible.name: canvasPanel.tr("studio.catalog.addWidgetAccessible", { name: catalogCard.meta.displayName || spec.name }, "Ajouter " + (catalogCard.meta.displayName || spec.name))

        background: Rectangle {
            radius: catalogCard.compact ? 7 : 10
            color: catalogCard.down ? canvasPanel.editorColors.pressed
                : catalogCard.hovered ? canvasPanel.editorColors.hover
                : canvasPanel.editorColors.surface
            border.width: (catalogCard.visualFocus || catalogCard.hovered) ? 1.5 : 1
            border.color: (catalogCard.visualFocus || catalogCard.hovered)
                ? canvasPanel.editorColors.accent
                : canvasPanel.editorColors.border
            Behavior on color { ColorAnimation { duration: 110 } }
            Behavior on border.color { ColorAnimation { duration: 110 } }
        }

        contentItem: Item {
            // Card layout (matches ui.png: top icon + size badge, bottom title + description).
            ColumnLayout {
                visible: !catalogCard.compact
                anchors.fill: parent
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        Layout.alignment: Qt.AlignVCenter
                        radius: 8
                        color: catalogCard.hovered ? canvasPanel.editorColors.selected : canvasPanel.editorColors.bg
                        border.width: 1
                        border.color: catalogCard.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.border

                        Image {
                            anchors.centerIn: parent
                            width: 17
                            height: 17
                            source: catalogCard.meta.iconPath ? Qt.resolvedUrl(catalogCard.meta.iconPath) : ""
                            sourceSize: Qt.size(34, 34)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            opacity: catalogCard.meta.isBrand ? 1.0 : 0.94
                            layer.enabled: !catalogCard.meta.isBrand
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: catalogCard.hovered ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.text
                                autoPaddingEnabled: false
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: Math.max(30, cardBadgeText.implicitWidth + 10)
                        implicitHeight: 20
                        radius: 6
                        color: catalogCard.onPage ? canvasPanel.editorColors.accent : canvasPanel.editorColors.bg
                        border.width: 1
                        border.color: catalogCard.onPage ? canvasPanel.editorColors.accent : canvasPanel.editorColors.border

                        Text {
                            id: cardBadgeText
                            anchors.centerIn: parent
                            text: catalogCard.onPage
                                ? (catalogCard.meta.isSingle ? canvasPanel.tr("catalog.tag.active", null, "Actif") : "×" + catalogCard.pageCount)
                                : catalogCard.meta.tagText
                            font.pixelSize: 10
                            font.bold: true
                            color: catalogCard.onPage ? canvasPanel.editorColors.onAccent : canvasPanel.editorColors.muted
                            textFormat: Text.PlainText
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: catalogCard.meta.displayName || catalogCard.spec.name
                        font.pixelSize: 13
                        font.bold: true
                        color: canvasPanel.editorColors.text
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Text {
                        Layout.fillWidth: true
                        text: catalogCard.meta.subtitle
                        font.pixelSize: 11
                        color: canvasPanel.editorColors.muted
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }

            // Compact dense list row.
            RowLayout {
                visible: catalogCard.compact
                anchors.fill: parent
                spacing: 7

                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignVCenter
                    radius: 5
                    color: catalogCard.hovered ? canvasPanel.editorColors.selected : canvasPanel.editorColors.bg
                    border.width: catalogCard.hovered ? 1 : 0
                    border.color: canvasPanel.editorColors.accent

                    Image {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        source: catalogCard.meta.iconPath ? Qt.resolvedUrl(catalogCard.meta.iconPath) : ""
                        sourceSize: Qt.size(28, 28)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        opacity: catalogCard.meta.isBrand ? 1.0 : 0.92
                        layer.enabled: !catalogCard.meta.isBrand
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: catalogCard.hovered ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.text
                            autoPaddingEnabled: false
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: catalogCard.meta.displayName || catalogCard.spec.name
                    font.pixelSize: 12
                    font.bold: true
                    color: canvasPanel.editorColors.text
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    visible: catalogCard.width >= 240 && catalogCard.meta.subtitle.length > 0
                    text: catalogCard.meta.subtitle
                    font.pixelSize: 11
                    color: canvasPanel.editorColors.muted
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Rectangle {
                    implicitWidth: Math.max(26, compactBadgeText.implicitWidth + 8)
                    implicitHeight: 18
                    radius: 5
                    color: catalogCard.onPage ? canvasPanel.editorColors.accent : canvasPanel.editorColors.bg
                    border.width: 1
                    border.color: catalogCard.onPage ? canvasPanel.editorColors.accent : canvasPanel.editorColors.border

                    Text {
                        id: compactBadgeText
                        anchors.centerIn: parent
                        text: catalogCard.onPage
                            ? (catalogCard.meta.isSingle ? canvasPanel.tr("catalog.tag.active", null, "Actif") : "×" + catalogCard.pageCount)
                            : catalogCard.meta.tagText
                        font.pixelSize: 10
                        font.bold: catalogCard.onPage
                        color: catalogCard.onPage ? canvasPanel.editorColors.onAccent : canvasPanel.editorColors.muted
                        textFormat: Text.PlainText
                    }
                }

                Text {
                    text: "+"
                    font.pixelSize: 13
                    font.bold: true
                    color: canvasPanel.editorColors.accent
                    opacity: catalogCard.hovered ? 1.0 : 0.35
                    Behavior on opacity { NumberAnimation { duration: 110 } }
                    textFormat: Text.PlainText
                }
            }
        }

        ToolTip {
            id: cardTip
            visible: catalogCard.hovered && catalogCard.meta.tooltip.length > 0
            delay: 500
            text: catalogCard.meta.tooltip
            background: Rectangle {
                color: canvasPanel.editorColors.panel
                border.width: 1
                border.color: canvasPanel.editorColors.border
                radius: 6
            }
            contentItem: Text {
                text: cardTip.text
                color: canvasPanel.editorColors.text
                font.pixelSize: 11
                textFormat: Text.PlainText
            }
        }
    }

    component CategoryPillButton: Button {
        id: pillBtn
        required property var entry
        property bool selected: false
        property bool searchActive: false
        property bool draggable: false
        property bool dragging: false
        readonly property int displayCount: searchActive ? entry.matchCount : entry.count
        readonly property bool dimmed: searchActive && displayCount === 0 && !selected
        objectName: "catalogPill_" + (entry.id || "all")
        implicitHeight: 30
        leftPadding: 11
        rightPadding: 11
        topPadding: 0
        bottomPadding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: dimmed ? 0.42 : 1.0
        Accessible.name: entry.label + " (" + displayCount + ")"
        onClicked: canvasPanel.selectCatalogCategory(entry.id)

        HoverHandler {
            cursorShape: pillBtn.dragging ? Qt.ClosedHandCursor
                : pillBtn.draggable ? Qt.OpenHandCursor : Qt.PointingHandCursor
        }

        background: Rectangle {
            radius: 9
            color: pillBtn.selected ? canvasPanel.editorColors.accent
                : pillBtn.down ? canvasPanel.editorColors.pressed
                : pillBtn.hovered ? canvasPanel.editorColors.hover
                : canvasPanel.editorColors.surface
            border.width: 1
            border.color: pillBtn.selected ? canvasPanel.editorColors.accent
                : pillBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.border
            Behavior on color { ColorAnimation { duration: 110 } }
        }

        contentItem: RowLayout {
            spacing: 6
            Image {
                visible: !!pillBtn.entry.icon
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                Layout.alignment: Qt.AlignVCenter
                source: pillBtn.entry.icon ? Qt.resolvedUrl(pillBtn.entry.icon) : ""
                sourceSize: Qt.size(28, 28)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: !pillBtn.entry.brand
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: pillBtn.selected ? canvasPanel.editorColors.onAccent
                        : pillBtn.hovered ? canvasPanel.editorColors.text : canvasPanel.editorColors.muted
                    autoPaddingEnabled: false
                }
            }
            Text {
                text: pillBtn.entry.label + " (" + pillBtn.displayCount + ")"
                font.pixelSize: 12
                font.bold: pillBtn.selected
                color: pillBtn.selected ? canvasPanel.editorColors.onAccent
                    : pillBtn.hovered ? canvasPanel.editorColors.text : canvasPanel.editorColors.muted
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
            }
        }
    }

    Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumWidth:0; spacing:8
    SplitView {
        id: canvasCatalogSplit
        objectName: "canvasCatalogSplit"
        Layout.fillWidth: true
        Layout.fillHeight: true
        orientation: Qt.Vertical

        onHeightChanged: {
            if (!resizing && !canvasPanel.catalogCollapsed && !canvasPanel.canvasMaximized && height > 200)
                canvasPanel.syncCanvasSplitHeight()
        }
        onResizingChanged: {
            if (!resizing && !canvasPanel.catalogCollapsed && !canvasPanel.canvasMaximized && height > 200) {
                const ratio = CatalogLogic.clampCanvasRatio(previewSlot.height / height)
                canvasPanel.canvasSplitRatio = ratio
                if (win && typeof win.catalogCanvasRatio === "number")
                    win.catalogCanvasRatio = ratio
            }
        }

        handle: Rectangle {
            id: splitHandleRect
            objectName: "canvasCatalogSplitHandle"
            readonly property bool activeHandle: !canvasPanel.canvasMaximized && !canvasPanel.catalogCollapsed && (SplitHandle.pressed || SplitHandle.hovered)
            implicitHeight: canvasPanel.canvasMaximized ? 0 : 12
            visible: !canvasPanel.canvasMaximized
            enabled: !canvasPanel.canvasMaximized && !canvasPanel.catalogCollapsed
            color: canvasPanel.editorColors.bg

            Rectangle {
                visible: splitHandleRect.activeHandle
                anchors.centerIn: parent
                width: parent.width
                height: 3
                radius: 1.5
                color: canvasPanel.editorColors.accent
            }
        }

        StudioSection {
            id: previewSlot
            objectName: "canvasPreviewSlot"
            theme: canvasPanel.editorColors
            clip: true
            readonly property int canvasCols: win && win.store && win.store.canvasCols ? win.store.canvasCols : 64
            readonly property int canvasRows: win && win.store && win.store.canvasRows ? win.store.canvasRows : 18
            readonly property int headerChromeHeight: 62
            readonly property real maxFrameHeight: Math.max(180, Math.round(Math.max(1, width - 36) * canvasRows / canvasCols + 16 + headerChromeHeight))
            SplitView.fillWidth: true
            SplitView.fillHeight: canvasPanel.catalogCollapsed || canvasPanel.canvasMaximized
            SplitView.minimumHeight: 180
            SplitView.maximumHeight: canvasPanel.canvasMaximized
                ? Math.max(220, canvasCatalogSplit.height)
                : canvasPanel.catalogCollapsed
                    ? Math.max(220, canvasCatalogSplit.height - canvasPanel.collapsedCatalogHeight)
                    : Math.max(180, Math.min(canvasCatalogSplit.height - 150, previewSlot.maxFrameHeight))
            SplitView.preferredHeight: Math.max(180, Math.min(previewSlot.maxFrameHeight, Math.round(canvasPanel.viewportHeight * canvasPanel.canvasSplitRatio)))
            onWidthChanged: if (!canvasCatalogSplit.resizing && !canvasPanel.catalogCollapsed && !canvasPanel.canvasMaximized) canvasPanel.syncCanvasSplitHeight()
            onCanvasColsChanged: if (!canvasCatalogSplit.resizing && !canvasPanel.catalogCollapsed && !canvasPanel.canvasMaximized) canvasPanel.syncCanvasSplitHeight()
            onCanvasRowsChanged: if (!canvasCatalogSplit.resizing && !canvasPanel.catalogCollapsed && !canvasPanel.canvasMaximized) canvasPanel.syncCanvasSplitHeight()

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
                            ToolTip {
                                id: canvasRenameTip
                                visible: canvasRenameBtn.hovered
                                delay: 300
                                text: canvasPanel.tr("studio.catalog.renamePage", null, "Renommer la page")
                                background: Rectangle {
                                    color: canvasPanel.editorColors.panel
                                    border.width: 1
                                    border.color: canvasPanel.editorColors.border
                                    radius: 6
                                }
                                contentItem: Text {
                                    text: canvasRenameTip.text
                                    color: canvasPanel.editorColors.text
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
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

                    // Pill group: Quick Studio Zoom control (− 100 % +), matching ui.png.
                    Rectangle {
                        objectName: "canvasZoomPill"
                        visible: !!(win && typeof win.changeZoom === "function")
                        Layout.preferredHeight: 34
                        implicitWidth: zoomPillRow.implicitWidth + 8
                        radius: 9
                        color: canvasPanel.editorColors.surface
                        border.width: 1
                        border.color: canvasPanel.editorColors.border

                        RowLayout {
                            id: zoomPillRow
                            anchors.centerIn: parent
                            spacing: 2

                            Button {
                                id: zoomOutBtn
                                objectName: "canvasZoomOutButton"
                                width: 24; height: 24; implicitWidth: 24; implicitHeight: 24; padding: 0
                                hoverEnabled: true; focusPolicy: Qt.NoFocus
                                enabled: !!(win && win.zoomPercent > 75)
                                Accessible.name: canvasPanel.tr("studio.catalog.zoomOut", null, "Réduire le zoom")
                                onClicked: if (win && win.changeZoom) win.changeZoom(Math.max(75, win.zoomPercent - 10))
                                background: Rectangle {
                                    radius: 6
                                    color: zoomOutBtn.down ? canvasPanel.editorColors.pressed : zoomOutBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                                }
                                contentItem: Text {
                                    text: "−"; font.pixelSize: 14; font.bold: true
                                    color: zoomOutBtn.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                }
                            }

                            Button {
                                id: zoomResetBtn
                                objectName: "canvasZoomResetButton"
                                implicitHeight: 24; leftPadding: 6; rightPadding: 6; topPadding: 0; bottomPadding: 0
                                hoverEnabled: true; focusPolicy: Qt.NoFocus
                                Accessible.name: canvasPanel.tr("studio.catalog.zoomReset", null, "Réinitialiser le zoom à 100 %")
                                onClicked: if (win && win.changeZoom) win.changeZoom(100)
                                background: Rectangle {
                                    radius: 6
                                    color: zoomResetBtn.down ? canvasPanel.editorColors.pressed : zoomResetBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                                }
                                contentItem: Text {
                                    text: (win ? win.zoomPercent : 100) + " %"
                                    font.pixelSize: 11; font.bold: true
                                    color: canvasPanel.editorColors.text
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                }
                            }

                            Button {
                                id: zoomInBtn
                                objectName: "canvasZoomInButton"
                                width: 24; height: 24; implicitWidth: 24; implicitHeight: 24; padding: 0
                                hoverEnabled: true; focusPolicy: Qt.NoFocus
                                enabled: !!(win && win.zoomPercent < 200)
                                Accessible.name: canvasPanel.tr("studio.catalog.zoomIn", null, "Augmenter le zoom")
                                onClicked: if (win && win.changeZoom) win.changeZoom(Math.min(200, win.zoomPercent + 10))
                                background: Rectangle {
                                    radius: 6
                                    color: zoomInBtn.down ? canvasPanel.editorColors.pressed : zoomInBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                                }
                                contentItem: Text {
                                    text: "+"; font.pixelSize: 14; font.bold: true
                                    color: zoomInBtn.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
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
                            musicService:win.service.musicService; folderPath:block.path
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
                            label:block.label; path:block.path; twitchAccountId:block.twitchAccountId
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
                                    source:block.path.startsWith("/")?"file://"+block.path:block.path.startsWith("file://")?block.path:""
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
            }
        }

        StudioSection {
            id: catalogPane
            objectName: "studioCatalogPane"
            visible: !canvasPanel.canvasMaximized
            theme: canvasPanel.editorColors
            clip: true
            SplitView.fillWidth: true
            SplitView.fillHeight: !canvasPanel.catalogCollapsed && !canvasPanel.canvasMaximized
            SplitView.minimumHeight: canvasPanel.canvasMaximized ? 0 : (canvasPanel.catalogCollapsed ? canvasPanel.collapsedCatalogHeight : 148)
            SplitView.maximumHeight: canvasPanel.canvasMaximized ? 0 : (canvasPanel.catalogCollapsed ? canvasPanel.collapsedCatalogHeight : Math.max(200, canvasCatalogSplit.height - 126))
            SplitView.preferredHeight: canvasPanel.canvasMaximized ? 0 : (canvasPanel.catalogCollapsed ? canvasPanel.collapsedCatalogHeight : Math.max(180, Math.round(canvasCatalogSplit.height * (1 - canvasPanel.canvasSplitRatio))))

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                // Modern widget library header bar (matches ui.png): title + badge on left, search + density + collapse on right.
                RowLayout {
                    id: catalogHeaderRow
                    objectName: "catalogHeaderRow"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    spacing: 8

                    Item {
                        Layout.preferredWidth: headerTitleRow.implicitWidth
                        Layout.preferredHeight: 28
                        RowLayout {
                            id: headerTitleRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            StudioHeading {
                                theme: canvasPanel.editorColors
                                text: canvasPanel.tr("studio.catalog.heading", null, "Bibliothèque de widgets")
                            }
                            Rectangle {
                                implicitWidth: Math.max(26, catalogCountBadge.implicitWidth + 10)
                                implicitHeight: 20
                                radius: 10
                                color: canvasPanel.catalogSearchActive || canvasPanel.selectedCategoryId.length > 0
                                    ? canvasPanel.editorColors.selected
                                    : canvasPanel.editorColors.surface
                                border.width: 1
                                border.color: canvasPanel.catalogSearchActive || canvasPanel.selectedCategoryId.length > 0
                                    ? canvasPanel.editorColors.accent
                                    : canvasPanel.editorColors.border

                                Text {
                                    id: catalogCountBadge
                                    anchors.centerIn: parent
                                    text: (canvasPanel.catalogSearchActive || canvasPanel.selectedCategoryId.length > 0)
                                        ? (canvasPanel.catalogVisibleCount + " / " + canvasPanel.catalogTotalCount)
                                        : String(canvasPanel.catalogTotalCount)
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: (canvasPanel.catalogSearchActive || canvasPanel.selectedCategoryId.length > 0)
                                        ? canvasPanel.editorColors.accentText
                                        : canvasPanel.editorColors.muted
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: canvasPanel.toggleCatalogCollapsed()
                        }
                    }

                    // Collapsed prompt stretching across the folded bar so clicking anywhere expands it.
                    Item {
                        visible: canvasPanel.catalogCollapsed
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26

                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                            text: canvasPanel.tr("studio.catalog.clickToOpen", null, "Cliquer pour ouvrir le catalogue")
                            font.pixelSize: 11
                            color: canvasPanel.editorColors.muted
                            textFormat: Text.PlainText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: canvasPanel.toggleCatalogCollapsed()
                        }
                    }

                    Item { visible: !canvasPanel.catalogCollapsed; Layout.fillWidth: true }

                    // Search field (rounded with magnifying glass icon, matching ui.png).
                    Item {
                        visible: !canvasPanel.catalogCollapsed
                        Layout.preferredWidth: Math.min(280, Math.max(150, catalogHeaderRow.width * 0.34))
                        Layout.minimumWidth: 140
                        Layout.preferredHeight: 30

                        TextField {
                            id: catalogSearchField
                            objectName: "catalogSearchField"
                            anchors.fill: parent
                            font.pixelSize: 12
                            leftPadding: 30
                            rightPadding: clearSearchBtn.visible ? 26 : 10
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter
                            color: canvasPanel.editorColors.text
                            placeholderTextColor: canvasPanel.editorColors.muted
                            selectionColor: canvasPanel.editorColors.accent
                            selectedTextColor: canvasPanel.editorColors.onAccent
                            selectByMouse: true
                            placeholderText: canvasPanel.tr("studio.catalog.searchPlaceholder", null, "Rechercher un widget…")
                            background: Rectangle {
                                radius: 8
                                color: canvasPanel.editorColors.bg
                                border.width: catalogSearchField.activeFocus ? 1.5 : 1
                                border.color: catalogSearchField.activeFocus
                                    ? canvasPanel.editorColors.accent
                                    : canvasPanel.editorColors.border
                            }
                            Keys.onEscapePressed: event => {
                                if (text.length > 0) {
                                    text = ""
                                    event.accepted = true
                                } else {
                                    win.restoreSelectionFocus()
                                    event.accepted = true
                                }
                            }
                        }

                        Image {
                            anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                            width: 14
                            height: 14
                            source: Qt.resolvedUrl("icons/actions/search.svg")
                            sourceSize: Qt.size(28, 28)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: visible
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: catalogSearchField.activeFocus ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                autoPaddingEnabled: false
                            }
                        }

                        Button {
                            id: clearSearchBtn
                            objectName: "catalogSearchClearButton"
                            visible: catalogSearchField.text.length > 0
                            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                            width: 20
                            height: 20
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: canvasPanel.tr("studio.catalog.clearSearch", null, "Effacer la recherche")
                            onClicked: {
                                catalogSearchField.text = ""
                                catalogSearchField.forceActiveFocus()
                            }
                            background: Rectangle {
                                radius: 5
                                color: clearSearchBtn.down ? canvasPanel.editorColors.pressed
                                    : clearSearchBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                            }
                            contentItem: Text {
                                text: "×"
                                font.pixelSize: 14
                                font.bold: true
                                color: clearSearchBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Density toggle: Cards vs Compact list.
                    RowLayout {
                        visible: !canvasPanel.catalogCollapsed
                        spacing: 3

                        Button {
                            id: cardsModeBtn
                            objectName: "catalogViewCardsButton"
                            width: 28
                            height: 28
                            implicitWidth: 28
                            implicitHeight: 28
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: canvasPanel.tr("studio.catalog.cardsView", null, "Vue cartes")
                            onClicked: canvasPanel.setCatalogCompactMode(false)
                            background: StudioControlBackground {
                                owner: cardsModeBtn
                                ink: canvasPanel.editorColors
                                selected: !canvasPanel.catalogCompactMode
                            }
                            contentItem: Item {
                                id: cardsGlyphItem
                                readonly property color glyphInk: !canvasPanel.catalogCompactMode
                                    ? canvasPanel.editorColors.accentText
                                    : cardsModeBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                Grid {
                                    anchors.centerIn: parent
                                    columns: 2
                                    spacing: 2
                                    Repeater {
                                        model: 4
                                        Rectangle {
                                            width: 5
                                            height: 5
                                            radius: 1
                                            color: cardsGlyphItem.glyphInk
                                        }
                                    }
                                }
                            }
                            ToolTip {
                                id: cardsModeTip
                                visible: cardsModeBtn.hovered
                                delay: 300
                                text: canvasPanel.tr("studio.catalog.cardsViewTip", null, "Affichage en cartes")
                                background: Rectangle {
                                    color: canvasPanel.editorColors.panel
                                    border.width: 1
                                    border.color: canvasPanel.editorColors.border
                                    radius: 5
                                }
                                contentItem: Text {
                                    text: cardsModeTip.text
                                    color: canvasPanel.editorColors.text
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        Button {
                            id: compactModeBtn
                            objectName: "catalogViewCompactButton"
                            width: 28
                            height: 28
                            implicitWidth: 28
                            implicitHeight: 28
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: canvasPanel.tr("studio.catalog.compactView", null, "Vue liste dense")
                            onClicked: canvasPanel.setCatalogCompactMode(true)
                            background: StudioControlBackground {
                                owner: compactModeBtn
                                ink: canvasPanel.editorColors
                                selected: canvasPanel.catalogCompactMode
                            }
                            contentItem: Item {
                                id: compactGlyphItem
                                readonly property color glyphInk: canvasPanel.catalogCompactMode
                                    ? canvasPanel.editorColors.accentText
                                    : compactModeBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                Column {
                                    anchors.centerIn: parent
                                    spacing: 3
                                    Repeater {
                                        model: 3
                                        Rectangle {
                                            width: 12
                                            height: 2
                                            radius: 1
                                            color: compactGlyphItem.glyphInk
                                        }
                                    }
                                }
                            }
                            ToolTip {
                                id: compactModeTip
                                visible: compactModeBtn.hovered
                                delay: 300
                                text: canvasPanel.tr("studio.catalog.compactViewTip", null, "Affichage en liste dense")
                                background: Rectangle {
                                    color: canvasPanel.editorColors.panel
                                    border.width: 1
                                    border.color: canvasPanel.editorColors.border
                                    radius: 5
                                }
                                contentItem: Text {
                                    text: compactModeTip.text
                                    color: canvasPanel.editorColors.text
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }

                    Button {
                        id: catalogCollapseBtn
                        objectName: "catalogCollapseButton"
                        width: 28
                        height: 28
                        implicitWidth: 28
                        implicitHeight: 28
                        padding: 0
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        Accessible.name: canvasPanel.catalogCollapsed
                            ? canvasPanel.tr("studio.catalog.showCatalog", null, "Afficher le catalogue de widgets")
                            : canvasPanel.tr("studio.catalog.collapseCatalog", null, "Replier le catalogue de widgets")
                        onClicked: canvasPanel.toggleCatalogCollapsed()
                        background: StudioControlBackground {
                            owner: catalogCollapseBtn
                            ink: canvasPanel.editorColors
                            flat: true
                        }
                        contentItem: Item {
                            Image {
                                anchors.centerIn: parent
                                width: 14
                                height: 14
                                source: Qt.resolvedUrl(canvasPanel.catalogCollapsed ? "icons/actions/arrow-up.svg" : "icons/actions/arrow-down.svg")
                                sourceSize: Qt.size(28, 28)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    colorization: 1
                                    colorizationColor: catalogCollapseBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.text
                                    autoPaddingEnabled: false
                                }
                            }
                        }
                        ToolTip {
                            id: collapseCatTip
                            visible: catalogCollapseBtn.hovered
                            delay: 300
                            text: canvasPanel.catalogCollapsed
                                ? canvasPanel.tr("studio.catalog.showCatalog", null, "Afficher le catalogue de widgets")
                                : canvasPanel.tr("studio.catalog.collapseCatalogTip", null, "Replier le catalogue pour agrandir le canvas")
                            background: Rectangle {
                                color: canvasPanel.editorColors.panel
                                border.width: 1
                                border.color: canvasPanel.editorColors.border
                                radius: 5
                            }
                            contentItem: Text {
                                text: collapseCatTip.text
                                color: canvasPanel.editorColors.text
                                font.pixelSize: 11
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }

                // Horizontal scrollable category pills row (matches ui.png).
                Item {
                    id: catalogPillsStrip
                    objectName: "catalogCategoryPills"
                    visible: !canvasPanel.catalogCollapsed && canvasPanel.useCategoryPills
                    readonly property bool canScrollPills: pillsFlick.contentWidth > pillsFlick.width + 1
                    readonly property bool pillsDragging: pillsDragHandler.active || pillsScrollBar.pressed
                    Layout.fillWidth: true
                    Layout.preferredHeight: canScrollPills ? 46 : 30
                    Layout.bottomMargin: canScrollPills ? -8 : 0
                    clip: true

                    HoverHandler {
                        id: pillsStripHover
                        cursorShape: catalogPillsStrip.pillsDragging ? Qt.ClosedHandCursor
                            : catalogPillsStrip.canScrollPills ? Qt.OpenHandCursor : Qt.ArrowCursor
                        onHoveredChanged: {
                            if (hovered && catalogPillsStrip.canScrollPills)
                                pillsScrollBar.reveal()
                        }
                    }

                    DragHandler {
                        id: pillsDragHandler
                        objectName: "catalogPillsDragHandler"
                        target: null
                        enabled: catalogPillsStrip.canScrollPills
                        xAxis.enabled: true
                        yAxis.enabled: false
                        cursorShape: Qt.ClosedHandCursor
                        grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
                        property real startContentX: 0
                        onActiveChanged: {
                            if (active) {
                                startContentX = pillsFlick.contentX
                                pillsScrollBar.reveal()
                            } else {
                                pillsScrollBar.reveal()
                            }
                        }
                        onActiveTranslationChanged: {
                            if (!active) return
                            const maxX = Math.max(0, pillsFlick.contentWidth - pillsFlick.width)
                            pillsFlick.contentX = Math.max(0, Math.min(maxX, startContentX - activeTranslation.x))
                            pillsScrollBar.reveal()
                        }
                    }

                    Flickable {
                        id: pillsFlick
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            bottom: parent.bottom
                            bottomMargin: catalogPillsStrip.canScrollPills ? 16 : 0
                        }
                        contentWidth: pillsRow.implicitWidth
                        contentHeight: height
                        flickableDirection: Flickable.HorizontalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: false
                        clip: true

                        ScrollBar.horizontal: ScrollBar {
                            id: pillsScrollBar
                            objectName: "catalogPillsScrollBar"
                            parent: catalogPillsStrip
                            x: 0
                            y: pillsFlick.height + Math.round((catalogPillsStrip.height - pillsFlick.height - height) / 2)
                            width: catalogPillsStrip.width
                            height: 4
                            implicitHeight: 4
                            padding: 0
                            leftPadding: 2
                            rightPadding: 2
                            minimumSize: 0.14
                            z: 5
                            hoverEnabled: true
                            policy: ScrollBar.AsNeeded
                            readonly property bool canScroll: catalogPillsStrip.canScrollPills && size > 0 && size < 0.999
                            property bool scrollingRecent: false
                            readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed || pillsStripHover.hovered || pillsDragHandler.active)
                            visible: canScroll
                            function reveal() {
                                if (!canScroll) return
                                scrollingRecent = true
                                pillsScrollHideTimer.restart()
                            }
                            onCanScrollChanged: if (!canScroll) { pillsScrollHideTimer.stop(); scrollingRecent = false }
                            onPositionChanged: if (canScroll) reveal()
                            onActiveChanged: if (active && canScroll) reveal()
                            Timer {
                                id: pillsScrollHideTimer
                                interval: 1200
                                repeat: false
                                onTriggered: pillsScrollBar.scrollingRecent = false
                            }
                            contentItem: Rectangle {
                                implicitHeight: 4
                                implicitWidth: 28
                                radius: 2
                                color: pillsScrollBar.pressed ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                opacity: !pillsScrollBar.shown ? 0.0 : pillsScrollBar.pressed ? 0.68 : pillsScrollBar.hovered ? 0.50 : 0.34
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: pillsScrollBar.shown ? 130 : 280
                                        easing.type: pillsScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                                    }
                                }
                            }
                            HoverHandler {
                                cursorShape: pillsScrollBar.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            }
                            background: Rectangle {
                                implicitHeight: 4
                                radius: 2
                                color: "transparent"
                            }
                        }

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: event => {
                                const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                    ? event.angleDelta.x : event.angleDelta.y
                                pillsFlick.contentX = Math.max(0, Math.min(Math.max(0, pillsFlick.contentWidth - pillsFlick.width), pillsFlick.contentX - delta * 0.5))
                                pillsScrollBar.reveal()
                                event.accepted = true
                            }
                        }

                        RowLayout {
                            id: pillsRow
                            height: pillsFlick.height
                            spacing: 6

                            CategoryPillButton {
                                entry: canvasPanel.railModel.all
                                selected: canvasPanel.selectedCategoryId === ""
                                searchActive: canvasPanel.catalogSearchActive
                                draggable: catalogPillsStrip.canScrollPills
                                dragging: catalogPillsStrip.pillsDragging
                            }

                            Repeater {
                                model: canvasPanel.railModel.creation
                                delegate: CategoryPillButton {
                                    required property var modelData
                                    entry: modelData
                                    selected: canvasPanel.selectedCategoryId === modelData.id
                                    searchActive: canvasPanel.catalogSearchActive
                                    draggable: catalogPillsStrip.canScrollPills
                                    dragging: catalogPillsStrip.pillsDragging
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 18
                                Layout.alignment: Qt.AlignVCenter
                                color: canvasPanel.editorColors.border
                                opacity: 0.75
                            }

                            Repeater {
                                model: canvasPanel.railModel.monitoring
                                delegate: CategoryPillButton {
                                    required property var modelData
                                    entry: modelData
                                    selected: canvasPanel.selectedCategoryId === modelData.id
                                    searchActive: canvasPanel.catalogSearchActive
                                    draggable: catalogPillsStrip.canScrollPills
                                    dragging: catalogPillsStrip.pillsDragging
                                }
                            }
                        }
                    }
                }

                // Body: optional legacy category rail + grouped widget grid on the right.
                RowLayout {
                    visible: !canvasPanel.catalogCollapsed
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    // Left category rail (structured into Creation & Deck / Monitoring, shown when pills mode is off).
                    Rectangle {
                        id: catalogCategoryRail
                        objectName: "catalogCategoryFilter"
                        visible: !canvasPanel.useCategoryPills
                        property real animatedWidth: canvasPanel.catalogRailCollapsed ? canvasPanel.collapsedRailWidth : canvasPanel.expandedRailWidth
                        Behavior on animatedWidth { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        Layout.fillHeight: true
                        Layout.preferredWidth: animatedWidth
                        Layout.minimumWidth: animatedWidth
                        Layout.maximumWidth: animatedWidth
                        radius: 6
                        color: canvasPanel.editorColors.bg
                        border.width: 1
                        border.color: canvasPanel.editorColors.border
                        clip: true

                        ScrollView {
                            id: railScroll
                            anchors.fill: parent
                            anchors.margins: 4
                            clip: true
                            contentWidth: availableWidth
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                            ScrollBar.vertical: ScrollBar {
                                id: railScrollBar
                                objectName: "catalogRailScrollBar"
                                readonly property bool canScroll: size > 0 && size < 0.999
                                property bool scrollingRecent: false
                                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                                parent: railScroll
                                x: railScroll.width - width
                                y: railScroll.topPadding
                                height: railScroll.availableHeight
                                z: 5
                                width: canvasPanel.railScrollBarWidth
                                implicitWidth: canvasPanel.railScrollBarWidth
                                padding: 0
                                topPadding: 2
                                bottomPadding: 2
                                policy: ScrollBar.AsNeeded
                                visible: canScroll
                                hoverEnabled: true
                                minimumSize: 0.14
                                onCanScrollChanged: if (!canScroll) { railScrollHideTimer.stop(); scrollingRecent = false }
                                onPositionChanged: if (canScroll) { scrollingRecent = true; railScrollHideTimer.restart() }
                                onActiveChanged: if (active && canScroll) { scrollingRecent = true; railScrollHideTimer.restart() }
                                Timer {
                                    id: railScrollHideTimer
                                    interval: 450
                                    repeat: false
                                    onTriggered: railScrollBar.scrollingRecent = false
                                }
                                contentItem: Rectangle {
                                    implicitWidth: canvasPanel.railScrollBarWidth
                                    implicitHeight: 24
                                    radius: 2
                                    color: railScrollBar.pressed ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                    opacity: !railScrollBar.shown ? 0.0 : railScrollBar.pressed ? 0.68 : railScrollBar.hovered ? 0.50 : 0.30
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: railScrollBar.shown ? 110 : 240
                                            easing.type: railScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                                        }
                                    }
                                }
                                background: Rectangle { implicitWidth: canvasPanel.railScrollBarWidth; radius: 2; color: "transparent" }
                            }

                            ColumnLayout {
                                width: Math.max(0, railScroll.availableWidth - canvasPanel.railScrollGutter)
                                spacing: 2

                                // Rail top row: "Tout" + rail collapse button.
                                RowLayout {
                                    visible: !canvasPanel.catalogRailCollapsed
                                    Layout.fillWidth: true
                                    spacing: 2

                                    CatalogRailButton {
                                        entry: canvasPanel.railModel.all
                                        selected: canvasPanel.selectedCategoryId === ""
                                        iconOnly: false
                                        searchActive: canvasPanel.catalogSearchActive
                                    }

                                    Button {
                                        id: collapseRailBtn
                                        objectName: "catalogRailCollapseButton"
                                        width: 24
                                        height: 24
                                        implicitWidth: 24
                                        implicitHeight: 24
                                        padding: 0
                                        hoverEnabled: true
                                        focusPolicy: Qt.NoFocus
                                        Accessible.name: canvasPanel.tr("studio.catalog.collapseRail", null, "Rétracter le rail des catégories")
                                        onClicked: canvasPanel.toggleCatalogRailCollapsed()
                                        background: Rectangle {
                                            radius: 4
                                            color: collapseRailBtn.down ? canvasPanel.editorColors.pressed
                                                : collapseRailBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                                        }
                                        contentItem: Item {
                                            Image {
                                                anchors.centerIn: parent
                                                width: 13
                                                height: 13
                                                source: Qt.resolvedUrl("icons/actions/panel-collapse-left.svg")
                                                sourceSize: Qt.size(26, 26)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                layer.enabled: true
                                                layer.effect: MultiEffect {
                                                    colorization: 1
                                                    colorizationColor: collapseRailBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                                    autoPaddingEnabled: false
                                                }
                                            }
                                        }
                                        ToolTip {
                                            id: collapseRailTip
                                            visible: collapseRailBtn.hovered
                                            delay: 300
                                            text: canvasPanel.tr("studio.catalog.collapseRail", null, "Rétracter le rail des catégories")
                                            background: Rectangle {
                                                color: canvasPanel.editorColors.panel
                                                border.width: 1
                                                border.color: canvasPanel.editorColors.border
                                                radius: 5
                                            }
                                            contentItem: Text {
                                                text: collapseRailTip.text
                                                color: canvasPanel.editorColors.text
                                                font.pixelSize: 11
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }
                                }

                                // Collapsed rail expand button + "Tout" icon.
                                Button {
                                    id: expandRailBtn
                                    objectName: "catalogRailExpandButton"
                                    visible: canvasPanel.catalogRailCollapsed
                                    Layout.fillWidth: true
                                    implicitHeight: 24
                                    padding: 0
                                    hoverEnabled: true
                                    focusPolicy: Qt.NoFocus
                                    Accessible.name: canvasPanel.tr("studio.catalog.expandRail", null, "Déplier le rail des catégories")
                                    onClicked: canvasPanel.toggleCatalogRailCollapsed()
                                    background: Rectangle {
                                        radius: 4
                                        color: expandRailBtn.down ? canvasPanel.editorColors.pressed
                                            : expandRailBtn.hovered ? canvasPanel.editorColors.hover : "transparent"
                                    }
                                    contentItem: Item {
                                        Image {
                                            anchors.centerIn: parent
                                            width: 13
                                            height: 13
                                            source: Qt.resolvedUrl("icons/actions/panel-expand-right.svg")
                                            sourceSize: Qt.size(26, 26)
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            layer.enabled: true
                                            layer.effect: MultiEffect {
                                                colorization: 1
                                                colorizationColor: expandRailBtn.hovered ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                                autoPaddingEnabled: false
                                            }
                                        }
                                    }
                                    ToolTip {
                                        id: expandRailTip
                                        visible: expandRailBtn.hovered
                                        delay: 120
                                        x: expandRailBtn.width + 6
                                        y: Math.round((expandRailBtn.height - height) / 2)
                                        padding: 0
                                        text: canvasPanel.tr("studio.catalog.expandRail", null, "Déplier le rail des catégories")
                                        background: Rectangle {
                                            color: canvasPanel.editorColors.surface
                                            border.width: 2
                                            border.color: canvasPanel.editorColors.accent
                                            radius: 6
                                        }
                                        contentItem: Text {
                                            leftPadding: 10
                                            rightPadding: 10
                                            topPadding: 6
                                            bottomPadding: 6
                                            text: expandRailTip.text
                                            color: canvasPanel.editorColors.text
                                            font.pixelSize: 12
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }

                                CatalogRailButton {
                                    visible: canvasPanel.catalogRailCollapsed
                                    entry: canvasPanel.railModel.all
                                    selected: canvasPanel.selectedCategoryId === ""
                                    iconOnly: true
                                    searchActive: canvasPanel.catalogSearchActive
                                }

                                // Divider + Block 1: Création & Deck.
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 3
                                    Layout.bottomMargin: 2
                                    height: 1
                                    color: canvasPanel.editorColors.border
                                    opacity: 0.55
                                }

                                RowLayout {
                                    visible: !canvasPanel.catalogRailCollapsed
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 6
                                    Layout.rightMargin: 6
                                    Layout.bottomMargin: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: canvasPanel.tr("studio.catalog.blockCreation", null, "CRÉATION & DECK")
                                        font.pixelSize: 10
                                        font.bold: true
                                        font.letterSpacing: 0.5
                                        color: canvasPanel.editorColors.muted
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        text: String(canvasPanel.catalogSearchActive ? canvasPanel.railModel.creationMatches : canvasPanel.railModel.creationCount)
                                        font.pixelSize: 10
                                        color: canvasPanel.editorColors.muted
                                        textFormat: Text.PlainText
                                    }
                                }

                                Repeater {
                                    model: canvasPanel.railModel.creation
                                    delegate: CatalogRailButton {
                                        required property var modelData
                                        entry: modelData
                                        selected: canvasPanel.selectedCategoryId === modelData.id
                                        iconOnly: canvasPanel.catalogRailCollapsed
                                        searchActive: canvasPanel.catalogSearchActive
                                    }
                                }

                                // Divider + Block 2: Monitoring.
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 4
                                    Layout.bottomMargin: 2
                                    height: 1
                                    color: canvasPanel.editorColors.border
                                    opacity: 0.55
                                }

                                RowLayout {
                                    visible: !canvasPanel.catalogRailCollapsed
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 6
                                    Layout.rightMargin: 6
                                    Layout.bottomMargin: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: canvasPanel.tr("studio.catalog.blockMonitoring", null, "MONITORING")
                                        font.pixelSize: 10
                                        font.bold: true
                                        font.letterSpacing: 0.5
                                        color: canvasPanel.editorColors.muted
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        text: String(canvasPanel.catalogSearchActive ? canvasPanel.railModel.monitoringMatches : canvasPanel.railModel.monitoringCount)
                                        font.pixelSize: 10
                                        color: canvasPanel.editorColors.muted
                                        textFormat: Text.PlainText
                                    }
                                }

                                Repeater {
                                    model: canvasPanel.railModel.monitoring
                                    delegate: CatalogRailButton {
                                        required property var modelData
                                        entry: modelData
                                        selected: canvasPanel.selectedCategoryId === modelData.id
                                        iconOnly: canvasPanel.catalogRailCollapsed
                                        searchActive: canvasPanel.catalogSearchActive
                                    }
                                }
                            }
                        }
                    }

                    // Right grouped widget grid / compact list.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: canvasPanel.editorColors.bg
                        border.width: 1
                        border.color: canvasPanel.editorColors.border
                        clip: true

                        ScrollView {
                            id: catalogScroll
                            objectName: "catalogWidgetScroll"
                            anchors.fill: parent
                            anchors.margins: 6
                            clip: true
                            contentWidth: availableWidth
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                            ScrollBar.vertical: ScrollBar {
                                id: catalogScrollBar
                                objectName: "catalogWidgetScrollBar"
                                readonly property bool canScroll: size > 0 && size < 0.999
                                property bool scrollingRecent: false
                                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                                parent: catalogScroll
                                x: catalogScroll.width - width
                                y: catalogScroll.topPadding
                                height: catalogScroll.availableHeight
                                z: 5
                                width: canvasPanel.catalogScrollBarWidth
                                implicitWidth: canvasPanel.catalogScrollBarWidth
                                padding: 0
                                topPadding: 2
                                bottomPadding: 2
                                policy: ScrollBar.AsNeeded
                                visible: canScroll
                                hoverEnabled: true
                                minimumSize: 0.12
                                onCanScrollChanged: if (!canScroll) { catalogScrollHideTimer.stop(); scrollingRecent = false }
                                onPositionChanged: if (canScroll) { scrollingRecent = true; catalogScrollHideTimer.restart() }
                                onActiveChanged: if (active && canScroll) { scrollingRecent = true; catalogScrollHideTimer.restart() }
                                Timer {
                                    id: catalogScrollHideTimer
                                    interval: 450
                                    repeat: false
                                    onTriggered: catalogScrollBar.scrollingRecent = false
                                }
                                contentItem: Rectangle {
                                    implicitWidth: canvasPanel.catalogScrollBarWidth
                                    implicitHeight: 24
                                    radius: 2.5
                                    color: catalogScrollBar.pressed ? canvasPanel.editorColors.accent : canvasPanel.editorColors.muted
                                    opacity: !catalogScrollBar.shown ? 0.0 : catalogScrollBar.pressed ? 0.68 : catalogScrollBar.hovered ? 0.50 : 0.30
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: catalogScrollBar.shown ? 110 : 240
                                            easing.type: catalogScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                                        }
                                    }
                                }
                                background: Rectangle { implicitWidth: canvasPanel.catalogScrollBarWidth; radius: 2.5; color: "transparent" }
                            }

                            ColumnLayout {
                                id: catalogSectionsColumn
                                width: Math.max(0, catalogScroll.availableWidth - canvasPanel.catalogScrollGutter)
                                spacing: 10

                                // Empty state with helpful quick-reset actions.
                                ColumnLayout {
                                    visible: canvasPanel.catalogSections.length === 0
                                    Layout.fillWidth: true
                                    Layout.topMargin: 24
                                    spacing: 8

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: canvasPanel.catalogSearchActive
                                            ? canvasPanel.tr("studio.catalog.emptySearch", { query: canvasPanel.catalogSearchText.trim() }, "Aucun widget ne correspond à « " + canvasPanel.catalogSearchText.trim() + " »")
                                            : canvasPanel.tr("studio.catalog.emptyCategory", null, "Aucun widget dans cette catégorie")
                                        font.pixelSize: 13
                                        color: canvasPanel.editorColors.muted
                                        textFormat: Text.PlainText
                                    }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 8

                                        StudioButton {
                                            visible: canvasPanel.selectedCategoryId.length > 0 && canvasPanel.railModel.all.matchCount > 0
                                            text: canvasPanel.tr("studio.catalog.showAllMatches", { count: canvasPanel.railModel.all.matchCount }, "Voir les " + canvasPanel.railModel.all.matchCount + " résultats dans Tout")
                                            onClicked: canvasPanel.selectCatalogCategory("")
                                        }

                                        StudioButton {
                                            visible: canvasPanel.catalogSearchActive
                                            text: canvasPanel.tr("studio.catalog.clearSearch", null, "Effacer la recherche")
                                            onClicked: catalogSearchField.text = ""
                                        }
                                    }
                                }

                                Repeater {
                                    model: canvasPanel.catalogSections
                                    delegate: ColumnLayout {
                                        id: sectionBlock
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 5

                                        // Section divider shown when browsing "Tout", multi-category search results, or OBS subgroups.
                                        RowLayout {
                                            visible: canvasPanel.catalogSections.length > 1 || !!sectionBlock.modelData.isSubgroup
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Image {
                                                visible: !!sectionBlock.modelData.icon
                                                Layout.preferredWidth: 13
                                                Layout.preferredHeight: 13
                                                Layout.alignment: Qt.AlignVCenter
                                                source: sectionBlock.modelData.icon ? Qt.resolvedUrl(sectionBlock.modelData.icon) : ""
                                                sourceSize: Qt.size(24, 24)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                opacity: sectionBlock.modelData.brand ? 1.0 : 0.85
                                                layer.enabled: !sectionBlock.modelData.brand
                                                layer.effect: MultiEffect {
                                                    colorization: 1
                                                    colorizationColor: canvasPanel.editorColors.muted
                                                    autoPaddingEnabled: false
                                                }
                                            }

                                            Text {
                                                text: sectionBlock.modelData.title.toUpperCase()
                                                font.pixelSize: 11
                                                font.bold: true
                                                font.letterSpacing: 0.5
                                                color: canvasPanel.editorColors.muted
                                                textFormat: Text.PlainText
                                            }

                                            Text {
                                                text: "(" + sectionBlock.modelData.count + ")"
                                                font.pixelSize: 10
                                                color: canvasPanel.editorColors.muted
                                                opacity: 0.8
                                                textFormat: Text.PlainText
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 1
                                                color: canvasPanel.editorColors.border
                                                opacity: 0.45
                                            }
                                        }

                                        GridLayout {
                                            id: widgetCatGrid
                                            readonly property real availW: Math.max(168, catalogSectionsColumn.width)
                                            readonly property int gridCols: canvasPanel.catalogCompactMode
                                                ? Math.max(1, Math.floor((availW + 8) / 240))
                                                : Math.max(1, Math.floor((availW + 8) / 176))
                                            readonly property int cardWidth: canvasPanel.catalogCompactMode
                                                ? Math.max(120, Math.floor((availW - (gridCols - 1) * 8) / gridCols))
                                                : 168
                                            Layout.alignment: Qt.AlignLeft
                                            columns: gridCols
                                            columnSpacing: 8
                                            rowSpacing: canvasPanel.catalogCompactMode ? 4 : 8

                                            Repeater {
                                                model: sectionBlock.modelData.items
                                                delegate: CatalogWidgetCard {
                                                    required property var modelData
                                                    spec: modelData
                                                    singleCategory: canvasPanel.selectedCategoryId.length > 0 && canvasPanel.selectedCategoryId !== "summary"
                                                    compact: canvasPanel.catalogCompactMode
                                                    fixedWidth: widgetCatGrid.cardWidth
                                                    pageCount: canvasPanel.pageKindCounts[modelData.kind] || 0
                                                    onClicked:canvasPanel.addCatalogWidget(modelData.kind)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

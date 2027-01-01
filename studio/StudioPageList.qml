import QtQuick
import QtQuick.Effects
import "StudioPalette.js" as StudioPalette
import "PageReorder.js" as PageReorder
import QtQuick.Controls
import QtQuick.Layouts
import "../design" as Design
import "../modules/streamdeck/StreamDeck.js" as SD
import "../widgets/StreamDeckPad.js" as StreamDeckPad

StudioSection {
    id: listPanel
    readonly property var editorColors: StudioPalette.forItem(listPanel)
    readonly property bool lightChrome: StudioPalette.luminance(editorColors.bg) > 0.45
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function trn(baseKey, count, params, fallbackOne, fallbackOther) {
        if (i18n && typeof i18n.tn === "function") return i18n.tn(baseKey, count, params, fallbackOne, fallbackOther)
        const p = Object.assign({ count: count }, params || {})
        return tr(baseKey, p, Math.abs(Number(count)) === 1 ? fallbackOne : fallbackOther)
    }
    property bool collapsed: false
    property bool overlayMode: false
    readonly property int railScrollBarWidth: 4
    readonly property int railScrollGutter: 8
    theme: listPanel.editorColors
    clip: true
    signal deletePageRequested()
    signal collapseToggled()

    readonly property int rowHeight: 54
    readonly property int rowSpacing: 6
    readonly property int rowStride: rowHeight + rowSpacing
    readonly property int subRowHeight: 34
    readonly property int subRowSpacing: 4
    readonly property int subSectionTopGap: 4
    readonly property var sdRuntime: win && win.service ? win.service.streamDeckRuntime : null
    property var collapsedSubDecksMap: ({})

    function isSubDecksCollapsed(pid) {
        return !!(pid && collapsedSubDecksMap && collapsedSubDecksMap[String(pid)] === true)
    }

    function toggleSubDecksCollapsed(pid) {
        if (!pid) return
        const key = String(pid)
        const next = Object.assign({}, collapsedSubDecksMap || ({}))
        if (next[key]) delete next[key]
        else next[key] = true
        collapsedSubDecksMap = next
    }

    function virtualDecksForPage(pid) {
        if (win && win.store) win.store.revision
        if (sdRuntime) sdRuntime.configRevision
        if (!pid || !win || !win.store || !win.store.widgets) return []
        const widgetsModel = win.store.widgets
        const count = widgetsModel.count || 0
        if (count === 0) return []
        const cfg = sdRuntime && sdRuntime.config && sdRuntime.config.devices ? sdRuntime.config.devices : null
        const serials = cfg ? Object.keys(cfg) : []
        const out = []
        for (let i = 0; i < count; ++i) {
            const it = widgetsModel.get(i)
            if (!it || String(it.pid || "") !== String(pid) || it.kind !== "streamdeck_pad") continue
            let wanted = ""
            try {
                const prefs = JSON.parse(StreamDeckPad.effective(win.store, it.wid))
                wanted = String(prefs.deviceSerial || "").trim()
            } catch (e) {}
            let resolved = ""
            if (cfg) {
                if (wanted && cfg[wanted]) resolved = wanted
                else {
                    for (let j = 0; j < serials.length; ++j) {
                        const d = cfg[serials[j]]
                        if (d && d.enabled !== false && d.virtual === true) { resolved = serials[j]; break }
                    }
                    if (!resolved) {
                        for (let j = 0; j < serials.length; ++j) {
                            const d = cfg[serials[j]]
                            if (d && d.enabled !== false) { resolved = serials[j]; break }
                        }
                    }
                    if (!resolved && serials.length > 0) resolved = serials[0]
                }
            }
            const devCfg = (cfg && resolved && cfg[resolved]) ? cfg[resolved] : null
            const meta = devCfg ? SD.deviceModelInfo(devCfg) : null
            const displayName = (devCfg && (devCfg.label || devCfg.name)) ? String(devCfg.label || devCfg.name)
                : (it.label ? String(it.label) : (meta ? meta.name : "Stream Deck"))
            out.push({
                wid: String(it.wid),
                pid: String(pid),
                serial: resolved,
                name: displayName,
                gridLabel: meta ? (meta.cols + "×" + meta.rows) : ""
            })
        }
        return out
    }

    function pageRowHeightForIndex(idx) {
        if (!win || !win.store || !win.store.pages || idx < 0 || idx >= win.store.pages.count)
            return rowHeight
        const row = win.store.pages.get(idx)
        if (!row || !row.pid) return rowHeight
        if (isSubDecksCollapsed(row.pid)) return rowHeight
        const decks = virtualDecksForPage(row.pid)
        if (decks.length === 0) return rowHeight
        return rowHeight + subSectionTopGap + decks.length * subRowHeight + (decks.length - 1) * subRowSpacing
    }

    function pageRowTopY(idx) {
        let y = 0
        const count = (win && win.store && win.store.pages) ? win.store.pages.count : 0
        const lim = Math.max(0, Math.min(idx, count))
        for (let i = 0; i < lim; ++i)
            y += pageRowHeightForIndex(i) + rowSpacing
        return y
    }

    function targetSlotTopY(fromIdx, targetIdx) {
        const slot = PageReorder.targetVisualSlot(fromIdx, targetIdx)
        return pageRowTopY(slot)
    }

    function targetIndexForTopYVariable(topY, fromIdx) {
        const count = (win && win.store && win.store.pages) ? win.store.pages.count : 0
        if (count <= 1) return 0
        let bestSlot = 0
        let bestDist = Infinity
        for (let s = 0; s <= count; ++s) {
            const sy = pageRowTopY(s)
            const d = Math.abs(topY - sy)
            if (d < bestDist) {
                bestDist = d
                bestSlot = s
            }
        }
        if (fromIdx >= 0 && fromIdx < count) {
            if (bestSlot < fromIdx) return bestSlot
            if (bestSlot === fromIdx || bestSlot === fromIdx + 1) return fromIdx
            return Math.min(count - 1, bestSlot - 1)
        }
        return Math.max(0, Math.min(count - 1, bestSlot))
    }
    readonly property string pageSearchText: pageSearchField ? pageSearchField.text : ""
    readonly property string pageSearchNormalized: normalizePageSearch(pageSearchText)
    readonly property bool pageSearchActive: pageSearchNormalized.length > 0
    function normalizePageSearch(value) {
        if (!value) return ""
        let s = String(value).trim().toLowerCase()
        if (typeof s.normalize === "function")
            s = s.normalize("NFD").replace(/[\u0300-\u036f]/g, "")
        return s
    }
    readonly property int hoverActionsDelayMs: (win && typeof win.pageHoverActionsDelayMs === "number" && isFinite(win.pageHoverActionsDelayMs))
        ? Math.max(0, Math.min(10000, Math.round(win.pageHoverActionsDelayMs)))
        : 2000
    readonly property int currentPageIndex: {
        win.store.revision
        win.store.pages.count
        return win.store.pageIndex ? win.store.pageIndex(win.store.currentPage) : -1
    }

    property string editingPid: ""
    property string quickActionsPid: ""

    function resolvePageIcon(iconKey) {
        if (win && win.iconThemes && win.iconThemes.resolveIcon)
            return win.iconThemes.resolveIcon(iconKey)
        return { found: false, key: "", source: "", monochrome: true, label: "", fallback: false }
    }

    function showQuickHoverActions(pid) {
        if (!pid || !win.store.ready || pageListContainer.dragActive || pageListContainer.settling) return
        editingPid = ""
        quickActionsPid = pid
    }

    function clearQuickHoverActions() {
        quickActionsPid = ""
    }

    readonly property bool hasMultipleProfiles: {
        if (!win || !win.service || !win.service.profiles) return false
        win.service.profiles.revision
        return Array.isArray(win.service.profiles.profiles) && win.service.profiles.profiles.length > 1
    }

    readonly property var deckDisplays: {
        if (!win || !win.service || typeof win.service.activeDeckDisplayList !== "function") return []
        if (win.service.profiles) win.service.profiles.revision
        if (win.service.streamDeckRuntime) { win.service.streamDeckRuntime.configRevision; win.service.streamDeckRuntime.physicalDevices }
        if (win.store) win.store.configPath
        const list = win.service.activeDeckDisplayList()
        return Array.isArray(list) ? list : []
    }
    readonly property string editedDeckDisplay: {
        if (!win || !win.service || typeof win.service.editingDisplay !== "function") return ""
        if (win.service.profiles) win.service.profiles.revision
        if (win.service.streamDeckRuntime) { win.service.streamDeckRuntime.configRevision; win.service.streamDeckRuntime.physicalDevices }
        if (win.store) win.store.configPath
        return String(win.service.editingDisplay() || "")
    }
    readonly property string editedDeckDisplayLabel: {
        const entry = deckDisplays.find(d => d.name === editedDeckDisplay)
        return entry && entry.label ? String(entry.label) : editedDeckDisplay
    }
    property bool hideDeviceSelector: false
    readonly property bool showDeckDisplaySelector: !hideDeviceSelector && deckDisplays.length > 1
    readonly property bool useDeckDisplayCombo: {
        if (deckDisplays.length <= 1) return false
        const avail = Math.max(120, listPanel.width - 18)
        let needed = (deckDisplays.length - 1) * 4
        for (let i = 0; i < deckDisplays.length; ++i) {
            const label = String(deckDisplays[i].label || deckDisplays[i].name || "")
            needed += Math.max(66, label.length * 8 + 20)
        }
        return needed > avail
    }
    readonly property var deckDisplayComboModel: deckDisplays.map(d => ({
        value: d.name,
        label: (d.label || d.name)
            + (d.label && d.label !== d.name ? " (" + d.name + ")" : "")
            + " · " + d.canvasCols + "×" + d.canvasRows
            + (d.fullscreen === false ? (" · " + listPanel.tr("deck.overview.windowedButton", null, "Fenêtre").toLowerCase()) : "")
    }))

    function selectDeckDisplay(entry) {
        if (!entry || !win || !win.service || typeof win.service.editDisplayInStudio !== "function") return
        if (entry.name === editedDeckDisplay) return
        clearQuickHoverActions()
        editingPid = ""
        win.service.editDisplayInStudio(entry.name, entry.canvasCols || 64, entry.canvasRows || 18)
    }

    function cycleDeckDisplay() {
        if (deckDisplays.length < 2) return
        const idx = deckDisplays.findIndex(d => d.name === editedDeckDisplay)
        const next = deckDisplays[(idx + 1 + deckDisplays.length) % deckDisplays.length]
        selectDeckDisplay(next)
    }

    function openPageTransfer(pid) {
        clearQuickHoverActions()
        if (win && win.openProfileTransfer && pid)
            win.openProfileTransfer({ section: "pages", pages: [pid] })
    }

    function openIconPicker(pid) {
        clearQuickHoverActions()
        if (win && win.openPageIconPicker && pid) win.openPageIconPicker(pid)
    }

    onVisibleChanged: {
        if (!visible) {
            editingPid = ""
            quickActionsPid = ""
            pageListContainer.cancelDragImmediately()
        }
    }

    function createPage(monitoring) {
        editingPid = ""
        const previous = win.store.currentPage
        if (monitoring) win.store.addMonitoringPreset()
        else win.store.addPage()
        if (win.store.currentPage === previous) return
        pageList.positionViewAtEnd()
        win.restoreSelectionFocus()
    }

    function duplicatePageById(pid) {
        editingPid = ""
        if (!win.store.duplicatePage) return
        const targetPid = pid || win.store.currentPage
        const created = win.store.duplicatePage(targetPid)
        if (!created) return
        const idx = win.store.pageIndex ? win.store.pageIndex(created) : -1
        if (idx >= 0) pageList.positionViewAtIndex(idx, ListView.Contain)
        win.restoreSelectionFocus()
    }

    function duplicateCurrentPage() {
        duplicatePageById(win.store.currentPage)
    }

    function requestDeletePageById(pid) {
        if (!pid) return
        editingPid = ""
        if (pid === win.store.currentPage) {
            listPanel.deletePageRequested()
        } else if (win.requestDeletion) {
            win.requestDeletion("page", pid)
        } else {
            if (win.store.choosePage) win.store.choosePage(pid)
            listPanel.deletePageRequested()
        }
    }

    function startInlineRename(pid) {
        if (!win.store.ready || !pid) return
        pageListContainer.cancelDragImmediately()
        editingPid = pid
    }

    function commitInlineRename(pid, value) {
        if (editingPid !== pid) return
        editingPid = ""
        if (win.store.renamePage) win.store.renamePage(value, pid)
        win.restoreSelectionFocus()
    }

    function cancelInlineRename() {
        if (!editingPid) return
        editingPid = ""
        win.restoreSelectionFocus()
    }

    component PageActionButton: Button {
        id: actionBtn
        required property string iconFile
        required property string tip
        property bool destructive: false
        readonly property color glyphColor: !enabled
            ? listPanel.editorColors.disabled
            : (destructive && (hovered || down))
                ? listPanel.editorColors.danger
                : hovered ? listPanel.editorColors.accent : listPanel.editorColors.text

        Layout.fillWidth: true
        implicitWidth: 28
        implicitHeight: 30
        padding: 0
        hoverEnabled: true
        Accessible.name: tip
        background: StudioControlBackground {
            owner: actionBtn
            ink: listPanel.editorColors
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: Qt.resolvedUrl("icons/actions/" + actionBtn.iconFile)
                sourceSize: Qt.size(30, 30)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: actionBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        Design.EdgeToolTip {
            palette: listPanel.editorColors
            uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
            id: actionTip
            visible: actionBtn.hovered && actionBtn.tip.length > 0
            delay: 350
            text: actionBtn.tip
        }
    }

    component RowOverlayAction: Button {
        id: overlayBtn
        required property string iconFile
        required property string tip
        property bool destructive: false
        readonly property color glyphColor: !enabled
            ? listPanel.editorColors.disabled
            : (destructive && (hovered || down))
                ? listPanel.editorColors.danger
                : hovered ? listPanel.editorColors.accent : listPanel.editorColors.text

        width: 21
        height: 21
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        opacity: enabled ? 1.0 : 0.42
        background: Rectangle {
            radius: 4
            color: overlayBtn.down ? listPanel.editorColors.pressed
                : overlayBtn.hovered ? listPanel.editorColors.hover : "transparent"
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 12
                height: 12
                source: Qt.resolvedUrl("icons/actions/" + overlayBtn.iconFile)
                sourceSize: Qt.size(24, 24)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: overlayBtn.visible
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: overlayBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        Design.EdgeToolTip {
            palette: listPanel.editorColors
            uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
            id: overlayTip
            visible: overlayBtn.hovered && overlayBtn.tip.length > 0
            delay: 300
            text: overlayBtn.tip
        }
    }

    onCollapsedChanged: {
        if (collapsed) {
            editingPid = ""
            quickActionsPid = ""
            pageListContainer.cancelDragImmediately()
        }
    }

    Layout.preferredWidth:224; Layout.fillHeight:true

    // Compact icon rail shown when the page column is collapsed (matches collapsed catalog rail).
    component PageRailButton: Button {
        id: pageRailBtn
        required property string pagePid
        required property string pageName
        property string pageIconKey: ""
        property int widgetCount: 0
        property bool selected: false
        readonly property var resolvedIcon: {
            if (listPanel.win && listPanel.win.iconThemes) listPanel.win.iconThemes.revision
            if (listPanel.win && listPanel.win.store) listPanel.win.store.revision
            return listPanel.resolvePageIcon(pageIconKey)
        }
        readonly property bool hasCustomIcon: !!(resolvedIcon && resolvedIcon.found && resolvedIcon.source)
        readonly property bool iconMonochrome: !hasCustomIcon || !!resolvedIcon.monochrome
        readonly property color glyphColor: selected ? listPanel.editorColors.accentText
            : hovered ? listPanel.editorColors.text
            : listPanel.editorColors.muted

        objectName: "pageRailItem_" + pagePid
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: pageName + " (" + widgetCount + ")"
        onClicked: {
            if (listPanel.win && listPanel.win.store && listPanel.win.store.choosePage) {
                listPanel.win.store.choosePage(pagePid)
                if (listPanel.win.restoreSelectionFocus) listPanel.win.restoreSelectionFocus()
            }
        }

        background: StudioControlBackground {
            owner: pageRailBtn
            ink: listPanel.editorColors
            flat: true
            selected: pageRailBtn.selected
        }

        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: pageRailBtn.hasCustomIcon && !pageRailBtn.iconMonochrome ? 18 : 16
                height: width
                source: pageRailBtn.hasCustomIcon ? pageRailBtn.resolvedIcon.source : Qt.resolvedUrl("icons/actions/page.svg")
                sourceSize: Qt.size(36, 36)
                fillMode: Image.PreserveAspectFit
                smooth: true
                opacity: pageRailBtn.selected ? 1.0 : 0.92
                layer.enabled: pageRailBtn.visible && pageRailBtn.iconMonochrome
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: pageRailBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }

        Design.EdgeToolTip {
            palette: listPanel.editorColors
            uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
            id: pageRailTip
            visible: pageRailBtn.hovered
            delay: 120
            x: pageRailBtn.width + 6
            y: Math.round((pageRailBtn.height - height) / 2)
            text: pageRailBtn.pageName + "  ·  " + listPanel.trn("studio.pages.widgetCount", pageRailBtn.widgetCount, null, "{count} widget", "{count} widgets")
        }
    }

    Item {
        id: collapsedPagesRail
        objectName: "collapsedPagesRail"
        anchors.fill: parent
        opacity: listPanel.collapsed ? 1.0 : 0.0
        visible: opacity > 0.01
        enabled: listPanel.collapsed
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            Button {
                id: expandPagesBtn
                objectName: "expandPagesButton"
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 30
                implicitHeight: 28
                padding: 0
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.name: listPanel.tr("studio.pages.expandColumn", null, "Afficher la colonne des pages")
                onClicked: listPanel.collapseToggled()
                background: StudioControlBackground {
                    owner: expandPagesBtn
                    ink: listPanel.editorColors
                    flat: true
                }
                contentItem: Item {
                    Image {
                        anchors.centerIn: parent
                        width: 15
                        height: 15
                        source: Qt.resolvedUrl("icons/actions/panel-expand-right.svg")
                        sourceSize: Qt.size(30, 30)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: expandPagesBtn.visible
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: expandPagesBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.text
                            autoPaddingEnabled: false
                        }
                    }
                }
                Design.EdgeToolTip {
                    palette: listPanel.editorColors
                    uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                    id: expandTip
                    visible: expandPagesBtn.hovered
                    delay: 120
                    x: expandPagesBtn.width + 6
                    y: Math.round((expandPagesBtn.height - height) / 2)
                    text: listPanel.tr("studio.pages.expandColumn", null, "Afficher la colonne des pages")
                }
            }

            Button {
                id: collapsedDeckDisplayBtn
                objectName: "collapsedDeckDisplayButton"
                visible: listPanel.showDeckDisplaySelector
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 32
                implicitHeight: 26
                padding: 0
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.name: listPanel.tr("studio.pages.deckSwitchAccessible", { name: listPanel.editedDeckDisplayLabel }, "Changer d’écran Deck édité (" + listPanel.editedDeckDisplayLabel + ")")
                onClicked: listPanel.cycleDeckDisplay()
                background: StudioControlBackground {
                    owner: collapsedDeckDisplayBtn
                    ink: listPanel.editorColors
                    selected: true
                }
                contentItem: Text {
                    readonly property int activeIdx: Math.max(0, listPanel.deckDisplays.findIndex(d => d.name === listPanel.editedDeckDisplay))
                    text: "D" + (activeIdx + 1)
                    color: listPanel.editorColors.accentText
                    font.pixelSize: 11
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                }
                Design.EdgeToolTip {
                    palette: listPanel.editorColors
                    uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                    id: collapsedDeckTip
                    visible: collapsedDeckDisplayBtn.hovered
                    delay: 120
                    x: collapsedDeckDisplayBtn.width + 6
                    y: Math.round((collapsedDeckDisplayBtn.height - height) / 2)
                    text: listPanel.tr("studio.pages.deckSwitchTooltip", { name: listPanel.editedDeckDisplayLabel, count: listPanel.deckDisplays.length }, "Écran Deck : " + listPanel.editedDeckDisplayLabel + " (" + listPanel.deckDisplays.length + " actifs) · cliquer pour basculer")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                height: 1
                color: listPanel.editorColors.border
                opacity: 0.55
            }

            ScrollView {
                id: collapsedPagesScroll
                objectName: "collapsedPagesScroll"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: collapsedRailBar
                    objectName: "collapsedPagesRailScrollBar"
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: collapsedPagesScroll
                    x: collapsedPagesScroll.width - width
                    y: collapsedPagesScroll.topPadding
                    height: collapsedPagesScroll.availableHeight
                    z: 5
                    visible: canScroll
                    padding: 0
                    policy: ScrollBar.AsNeeded
                    width: listPanel.railScrollBarWidth
                    minimumSize: 0.14
                    Timer {
                        id: collapsedRailFade
                        interval: 450
                        repeat: false
                        onTriggered: collapsedRailBar.scrollingRecent = false
                    }
                    onPositionChanged: {
                        if (canScroll) {
                            scrollingRecent = true
                            collapsedRailFade.restart()
                        }
                    }
                    contentItem: Rectangle {
                        implicitWidth: listPanel.railScrollBarWidth
                        implicitHeight: 24
                        radius: 2
                        color: collapsedRailBar.pressed ? listPanel.editorColors.accent : listPanel.editorColors.muted
                        opacity: !collapsedRailBar.shown ? 0.0 : collapsedRailBar.pressed ? 0.68 : collapsedRailBar.hovered ? 0.50 : 0.30
                        Behavior on opacity { NumberAnimation { duration: collapsedRailBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                    }
                    background: Item {}
                }

                ColumnLayout {
                    width: Math.max(0, collapsedPagesScroll.availableWidth - (collapsedRailBar.canScroll ? listPanel.railScrollGutter : 0))
                    spacing: 3

                    Repeater {
                        id: collapsedPagesRepeater
                        model: win.store.pages
                        delegate: Item {
                            id: railPageWrap
                            required property int index
                            required property string pid
                            required property string name
                            readonly property string pageIconKey: {
                                win.store.revision
                                if (!win.store.pages || index < 0 || index >= win.store.pages.count) return ""
                                const row = win.store.pages.get(index)
                                return row && row.icon ? String(row.icon) : ""
                            }
                            Layout.fillWidth: true
                            implicitHeight: 30
                            PageRailButton {
                                anchors.fill: parent
                                pagePid: railPageWrap.pid
                                pageName: railPageWrap.name
                                pageIconKey: railPageWrap.pageIconKey
                                selected: railPageWrap.pid === win.store.currentPage
                                widgetCount: {
                                    win.store.revision
                                    return win.store.items ? win.store.items(railPageWrap.pid).length : 0
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: expandedPagesContent
        anchors.fill:parent; anchors.margins:9; spacing:6
        opacity: listPanel.collapsed ? 0.0 : 1.0
        visible: opacity > 0.01
        enabled: !listPanel.collapsed
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }

        // Adaptive per-Deck display switcher (shown only when > 1 Deck display is active).
        ColumnLayout {
            id: deckDisplaySelector
            objectName: "pageListDeckDisplaySelector"
            visible: listPanel.showDeckDisplaySelector
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    Layout.fillWidth: true
                    text: listPanel.tr("studio.pages.deckDisplaysTitle", null, "ÉCRANS DECK")
                    color: listPanel.editorColors.muted
                    font.pixelSize: 10
                    font.bold: true
                    textFormat: Text.PlainText
                }
                Text {
                    text: listPanel.tr("studio.pages.deckDisplaysActive", { count: listPanel.deckDisplays.length }, listPanel.deckDisplays.length + " actifs")
                    color: listPanel.editorColors.accentText
                    font.pixelSize: 10
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }

            RowLayout {
                objectName: "pageListDeckDisplayButtons"
                visible: !listPanel.useDeckDisplayCombo
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: listPanel.deckDisplays
                    delegate: StudioButton {
                        id: deckBtn
                        required property var modelData
                        objectName: "pageListDeckBtn_" + modelData.name
                        Layout.fillWidth: true
                        implicitHeight: 30
                        leftPadding: 6
                        rightPadding: 6
                        topPadding: 4
                        bottomPadding: 4
                        font.pixelSize: 12
                        text: modelData.label || modelData.name
                        highlighted: modelData.name === listPanel.editedDeckDisplay
                        onClicked: listPanel.selectDeckDisplay(modelData)
                        Design.EdgeToolTip {
                            palette: listPanel.editorColors
                            uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                            id: deckBtnTip
                            visible: deckBtn.hovered
                            delay: 250
                            text: (deckBtn.modelData.label || deckBtn.modelData.name)
                                  + (deckBtn.modelData.label && deckBtn.modelData.label !== deckBtn.modelData.name ? " (" + deckBtn.modelData.name + ")" : "")
                                  + (deckBtn.modelData.model ? " · " + deckBtn.modelData.model : "")
                                  + " (" + deckBtn.modelData.canvasCols + "×" + deckBtn.modelData.canvasRows
                                  + " · " + (deckBtn.modelData.fullscreen === false
                                      ? listPanel.tr("deck.overview.windowedButton", null, "Fenêtre").toLowerCase()
                                      : listPanel.tr("deck.overview.fullscreenButton", null, "Plein écran").toLowerCase()) + ")"
                        }
                    }
                }
            }

            StudioComboBox {
                objectName: "pageListDeckDisplayCombo"
                visible: listPanel.useDeckDisplayCombo
                Layout.fillWidth: true
                implicitHeight: 32
                font.pixelSize: 12
                popupZoom: listPanel.win && Number.isFinite(listPanel.win.uiScale) ? listPanel.win.uiScale : 1
                Accessible.name: listPanel.tr("studio.pages.deckSelectAccessible", null, "Écran Deck à éditer")
                model: listPanel.deckDisplayComboModel
                textRole: "label"
                valueRole: "value"
                currentIndex: Math.max(0, listPanel.deckDisplayComboModel.findIndex(o => o.value === listPanel.editedDeckDisplay))
                onActivated: idx => {
                    if (idx >= 0 && idx < listPanel.deckDisplays.length)
                        listPanel.selectDeckDisplay(listPanel.deckDisplays[idx])
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 2
                height: 1
                color: listPanel.editorColors.border
                opacity: 0.7
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            StudioHeading { Layout.fillWidth: true; theme: listPanel.editorColors; text: listPanel.tr("studio.pages.heading", null, "PAGES") }
            Button {
                id: collapsePagesBtn
                objectName: "collapsePagesButton"
                width: 24
                height: 24
                implicitWidth: 24
                implicitHeight: 24
                padding: 0
                hoverEnabled: true
                Accessible.name: listPanel.overlayMode
                    ? listPanel.tr("studio.pages.pinColumn", null, "Épingler la colonne des pages")
                    : listPanel.tr("studio.pages.collapseColumn", null, "Rétracter la colonne des pages")
                onClicked: listPanel.collapseToggled()
                background: Rectangle {
                    radius: 4
                    color: collapsePagesBtn.down ? listPanel.editorColors.pressed
                        : collapsePagesBtn.hovered ? listPanel.editorColors.hover : "transparent"
                }
                contentItem: Item {
                    Image {
                        anchors.centerIn: parent
                        width: 15
                        height: 15
                        source: Qt.resolvedUrl(listPanel.overlayMode ? "icons/actions/panel-expand-right.svg" : "icons/actions/panel-collapse-left.svg")
                        sourceSize: Qt.size(30, 30)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: collapsePagesBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.muted
                            autoPaddingEnabled: false
                        }
                    }
                }
                Design.EdgeToolTip {
                    palette: listPanel.editorColors
                    uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                    id: collapseTip
                    visible: collapsePagesBtn.hovered
                    delay: 300
                    text: listPanel.overlayMode
                        ? listPanel.tr("studio.pages.pinColumn", null, "Épingler la colonne des pages")
                        : listPanel.tr("studio.pages.collapseColumn", null, "Rétracter la colonne des pages")
                }
            }
        }

        // Page search field (live filter, matching ui.png).
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 32

            TextField {
                id: pageSearchField
                objectName: "pageSearchField"
                anchors.fill: parent
                font.pixelSize: 12
                leftPadding: 30
                rightPadding: clearPageSearchBtn.visible ? 26 : 10
                topPadding: 0
                bottomPadding: 0
                verticalAlignment: TextInput.AlignVCenter
                color: listPanel.editorColors.text
                placeholderTextColor: listPanel.editorColors.muted
                selectionColor: listPanel.editorColors.accent
                selectedTextColor: listPanel.editorColors.onAccent
                selectByMouse: true
                placeholderText: listPanel.tr("studio.pages.searchPlaceholder", null, "Rechercher une page…")
                background: Rectangle {
                    radius: 8
                    color: listPanel.editorColors.bg
                    border.width: pageSearchField.activeFocus ? 1.5 : 1
                    border.color: pageSearchField.activeFocus
                        ? listPanel.editorColors.accent
                        : listPanel.editorColors.border
                }
                Keys.onEscapePressed: event => {
                    if (text.length > 0) {
                        text = ""
                        event.accepted = true
                    } else if (win && win.restoreSelectionFocus) {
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
                    colorizationColor: pageSearchField.activeFocus ? listPanel.editorColors.accent : listPanel.editorColors.muted
                    autoPaddingEnabled: false
                }
            }

            Button {
                id: clearPageSearchBtn
                objectName: "pageSearchClearButton"
                visible: pageSearchField.text.length > 0
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                width: 20
                height: 20
                padding: 0
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.name: listPanel.tr("studio.catalog.clearSearch", null, "Effacer la recherche")
                onClicked: {
                    pageSearchField.text = ""
                    pageSearchField.forceActiveFocus()
                }
                background: Rectangle {
                    radius: 5
                    color: clearPageSearchBtn.down ? listPanel.editorColors.pressed
                        : clearPageSearchBtn.hovered ? listPanel.editorColors.hover : "transparent"
                }
                contentItem: Text {
                    text: "×"
                    font.pixelSize: 13
                    font.bold: true
                    color: clearPageSearchBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.muted
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                }
            }
        }

        // Quick page action toolbar above the page list.
        RowLayout {
            id: pageActionBar
            objectName: "pageActionBar"
            Layout.fillWidth: true
            spacing: 4

            PageActionButton {
                objectName: "newPageButton"
                iconFile: "page-add.svg"
                tip: listPanel.tr("studio.pages.newPage", null, "Nouvelle page")
                enabled: win.store.ready && win.store.pages.count < 32
                onClicked: listPanel.createPage(false)
            }
            PageActionButton {
                objectName: "duplicatePageButton"
                iconFile: "page-duplicate.svg"
                tip: listPanel.tr("studio.pages.duplicatePage", null, "Dupliquer la page")
                enabled: win.store.ready && win.store.pages.count > 0 && win.store.pages.count < 32
                onClicked: listPanel.duplicateCurrentPage()
            }
            PageActionButton {
                objectName: "movePageUpButton"
                iconFile: "arrow-up.svg"
                tip: listPanel.tr("studio.pages.moveUp", null, "Monter la page")
                enabled: win.store.ready && listPanel.currentPageIndex > 0
                onClicked: { listPanel.editingPid = ""; win.store.movePage(-1) }
            }
            PageActionButton {
                objectName: "movePageDownButton"
                iconFile: "arrow-down.svg"
                tip: listPanel.tr("studio.pages.moveDown", null, "Descendre la page")
                enabled: win.store.ready && listPanel.currentPageIndex >= 0 && listPanel.currentPageIndex < win.store.pages.count - 1
                onClicked: { listPanel.editingPid = ""; win.store.movePage(1) }
            }
            PageActionButton {
                objectName: "deletePageButton"
                iconFile: "trash.svg"
                tip: listPanel.tr("studio.pages.deletePage", null, "Supprimer la page")
                destructive: true
                enabled: win.store.ready && win.store.pages.count > 1
                onClicked:listPanel.deletePageRequested()
                Keys.onPressed: event => win.deleteKey(event, "page", win.store.currentPage)
            }
        }

        Item {
            id: pageListContainer
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            Layout.preferredHeight: 160
            clip: true

            property bool dragActive: false
            property bool dragMoved: false
            property bool settling: false
            property bool settleCommit: false
            property bool suppressShiftAnim: false
            property bool suppressMoveTransition: false
            property string dragPid: ""
            property string dragName: ""
            property int dragFromIndex: -1
            property int lastOriginIndex: 0
            property int dragTargetIndex: -1
            property real dragStartY: 0
            property real dragPointerY: 0
            property real dragPressOffsetY: 20

            readonly property bool dragSelected: dragPid !== "" && dragPid === win.store.currentPage
            readonly property var dragItemsList: {
                win.store.revision
                return dragPid && win.store.items ? win.store.items(dragPid) : []
            }
            readonly property int dragWidgetCount: Array.isArray(dragItemsList) ? dragItemsList.length : 0
            readonly property int dragThumbCols: win.store && win.store.canvasCols ? win.store.canvasCols : 64
            readonly property int dragThumbRows: win.store && win.store.canvasRows ? win.store.canvasRows : 18
            readonly property string dragIconKey: {
                win.store.revision
                if (!dragPid || !win.store.pages) return ""
                for (let i = 0; i < win.store.pages.count; ++i) {
                    const row = win.store.pages.get(i)
                    if (row && row.pid === dragPid) return row.icon ? String(row.icon) : ""
                }
                return ""
            }
            readonly property var dragResolvedIcon: {
                if (listPanel.win && listPanel.win.iconThemes) listPanel.win.iconThemes.revision
                if (listPanel.win && listPanel.win.store) listPanel.win.store.revision
                return listPanel.resolvePageIcon(dragIconKey)
            }
            readonly property bool dragHasIcon: !!(dragResolvedIcon && dragResolvedIcon.found && dragResolvedIcon.source)

            readonly property int dragTargetVisualSlot: PageReorder.targetVisualSlot(dragFromIndex, dragTargetIndex)
            readonly property bool dragVisualActive: (dragActive && dragMoved) || settling
            readonly property bool hasDistinctTarget: dragVisualActive && dragTargetIndex >= 0 && dragTargetIndex !== dragFromIndex
            readonly property bool listScrollable: pageList.contentHeight > pageList.height + 1
            readonly property int scrollBarWidth: 5
            readonly property int scrollGutter: 9
            readonly property real rowWidth: Math.max(0, pageList.width - scrollGutter)
            readonly property real dragRowHeight: dragFromIndex >= 0 ? listPanel.pageRowHeightForIndex(dragFromIndex) : listPanel.rowHeight
            readonly property real dragRowStride: dragRowHeight + listPanel.rowSpacing
            readonly property real originSlotY: listPanel.pageRowTopY(dragFromIndex >= 0 ? dragFromIndex : lastOriginIndex) - pageList.contentY
            readonly property real targetSlotY: dragTargetVisualSlot >= 0 ? (listPanel.targetSlotTopY(dragFromIndex, dragTargetIndex) - pageList.contentY) : 0

            function clampGhostY(rawY) {
                const count = win.store.pages.count
                const extraSlot = pageListContainer.dragVisualActive ? dragRowStride : 0
                const totalStackHeight = Math.max(0, listPanel.pageRowTopY(count) - listPanel.rowSpacing + extraSlot)
                const stackMaxTop = Math.max(0, totalStackHeight - listPanel.rowHeight)
                const viewportMaxTop = Math.max(0, pageListContainer.height - listPanel.rowHeight)
                const maxY = Math.max(0, Math.min(viewportMaxTop, stackMaxTop - pageList.contentY))
                return Math.max(0, Math.min(maxY, Math.round(rawY)))
            }

            function updateDropTarget(pointerY) {
                const ghostTop = clampGhostY(pointerY - dragPressOffsetY)
                if (!settling) dragGhost.y = ghostTop
                const ghostTopContentY = ghostTop + pageList.contentY
                dragTargetIndex = listPanel.targetIndexForTopYVariable(ghostTopContentY, dragFromIndex)
            }

            function beginDrag(pid, name, index, pointerY, offsetY) {
                if (!win.store.ready || win.store.pages.count <= 1) return false
                if (settling) {
                    settleAnim.stop()
                    completeSettle()
                }
                listPanel.editingPid = ""
                dragStartAnim.stop()
                dragActive = true
                dragMoved = false
                settling = false
                settleCommit = false
                dragPid = pid
                dragName = name
                dragFromIndex = index
                lastOriginIndex = index
                dragTargetIndex = index
                dragStartY = pointerY
                dragPointerY = pointerY
                dragPressOffsetY = Math.max(0, Math.min(listPanel.rowHeight, offsetY))
                dragGhost.y = clampGhostY(listPanel.pageRowTopY(index) - pageList.contentY)
                dragGhost.scale = 1.0
                dragGhost.opacity = 0.0
                return true
            }

            function moveDrag(pointerY) {
                if (!dragActive) return
                dragPointerY = pointerY
                if (!dragMoved && Math.abs(pointerY - dragStartY) >= 4) {
                    dragMoved = true
                    dragStartAnim.restart()
                }
                if (dragMoved)
                    updateDropTarget(pointerY)
            }

            function finishDrag(commit) {
                if (!dragActive) return
                const pid = dragPid
                const moved = dragMoved
                if (!moved) {
                    resetDragState()
                    if (commit && pid && win.store.choosePage) {
                        win.store.choosePage(pid)
                        win.store.selectedWidget = ""
                    }
                    return
                }
                dragStartAnim.stop()
                dragActive = false
                settling = true
                settleCommit = commit
                if (!commit) dragTargetIndex = dragFromIndex
                settleYAnim.to = clampGhostY(listPanel.targetSlotTopY(dragFromIndex, dragTargetIndex) - pageList.contentY)
                settleAnim.restart()
            }

            function completeSettle() {
                if (!settling && !dragActive) return
                const doMove = settleCommit && dragTargetIndex >= 0 && dragTargetIndex !== dragFromIndex
                const pid = dragPid
                const target = dragTargetIndex
                suppressShiftAnim = true
                suppressMoveTransition = true
                resetDragState()
                if (doMove && win.store.movePageTo)
                    win.store.movePageTo(pid, target)
                const maxNormalY = Math.max(0, win.store.pages.count * listPanel.rowStride - listPanel.rowSpacing - pageList.height)
                if (pageList.contentY > maxNormalY)
                    pageList.contentY = maxNormalY
                Qt.callLater(function() {
                    pageListContainer.suppressShiftAnim = false
                    pageListContainer.suppressMoveTransition = false
                })
            }

            function cancelDragImmediately() {
                dragStartAnim.stop()
                settleAnim.stop()
                if (settling) {
                    completeSettle()
                } else {
                    resetDragState()
                }
            }

            function resetDragState() {
                dragActive = false
                dragMoved = false
                settling = false
                settleCommit = false
                dragPid = ""
                dragName = ""
                dragFromIndex = -1
                dragTargetIndex = -1
                dragGhost.opacity = 0.0
                dragGhost.scale = 1.0
            }

            Connections {
                target: win.store.pages
                function onCountChanged() {
                    if ((pageListContainer.dragActive || pageListContainer.settling) && pageListContainer.dragFromIndex >= win.store.pages.count)
                        pageListContainer.cancelDragImmediately()
                    if (listPanel.editingPid && win.store.pageIndex && win.store.pageIndex(listPanel.editingPid) < 0)
                        listPanel.editingPid = ""
                }
            }

            Timer {
                id: autoScrollTimer
                interval: 16
                repeat: true
                running: pageListContainer.dragActive && pageListContainer.dragMoved && pageListContainer.listScrollable
                onTriggered: {
                    const maxY = Math.max(0, pageList.contentHeight - pageList.height)
                    const delta = PageReorder.autoScrollDelta(pageListContainer.dragPointerY, pageList.height, 26)
                    if (delta === 0) return
                    const nextY = Math.max(0, Math.min(maxY, pageList.contentY + delta))
                    if (nextY !== pageList.contentY) {
                        pageList.contentY = nextY
                        pageListContainer.updateDropTarget(pageListContainer.dragPointerY)
                    }
                }
            }

            // Subtle darker tinted backdrop (never crushed to pure black) behind the dimmed original card during drag.
            Rectangle {
                id: originSlotShadow
                objectName: "pageOriginShadow"
                z: 0
                width: pageListContainer.rowWidth
                height: listPanel.rowHeight
                y: pageListContainer.originSlotY
                radius: 10
                color: listPanel.lightChrome
                    ? StudioPalette.mix(listPanel.editorColors.bg, listPanel.editorColors.border, 0.25)
                    : StudioPalette.mix(listPanel.editorColors.panel, listPanel.editorColors.bg, 0.72)
                border.width: 1
                border.color: listPanel.editorColors.border
                opacity: pageListContainer.dragVisualActive ? 0.65 : 0.0
                visible: opacity > 0.01
                Behavior on opacity {
                    enabled: !pageListContainer.suppressShiftAnim
                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                }
            }

            // Blank shaded placeholder button (no label, grip or icon) marking the opened target slot.
            Rectangle {
                id: targetSlotShadow
                objectName: "pageTargetShadow"
                z: 1
                width: pageListContainer.rowWidth
                height: listPanel.rowHeight
                y: pageListContainer.targetSlotY
                radius: 6
                color: listPanel.editorColors.bg
                border.width: 1.5
                border.color: listPanel.editorColors.accent
                opacity: pageListContainer.hasDistinctTarget ? 0.90 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    enabled: !pageListContainer.suppressShiftAnim
                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                }
                Behavior on y {
                    enabled: targetSlotShadow.opacity > 0.05 && !pageListContainer.suppressShiftAnim
                    NumberAnimation { duration: 105; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 5
                    color: "#30000000"
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 5
                    color: listPanel.editorColors.accent
                    opacity: 0.12
                }
            }

            ListView {
                id: pageList
                z: 2
                anchors.fill: parent
                clip: true
                model: win.store.pages
                spacing: listPanel.rowSpacing
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: !pageListContainer.dragActive && !pageListContainer.settling && pageListContainer.listScrollable
                footer: Item {
                    width: 1
                    height: pageListContainer.dragVisualActive ? listPanel.rowStride : 0
                }

                move: Transition {
                    enabled: !pageListContainer.suppressMoveTransition
                    NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
                }
                moveDisplaced: Transition {
                    enabled: !pageListContainer.suppressMoveTransition
                    NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
                }

                delegate: Item {
                    id: pageRow
                    required property int index
                    required property string pid
                    required property string name
                    readonly property string pageIconKey: {
                        win.store.revision
                        if (!win.store.pages || index < 0 || index >= win.store.pages.count) return ""
                        const row = win.store.pages.get(index)
                        return row && row.icon ? String(row.icon) : ""
                    }
                    readonly property bool isSelected: pid === win.store.currentPage
                    readonly property bool isEditing: listPanel.editingPid === pid
                    readonly property bool isDragged: pageListContainer.dragVisualActive && pageListContainer.dragPid === pid
                    readonly property bool matchesFilter: !listPanel.pageSearchActive || listPanel.normalizePageSearch(name).indexOf(listPanel.pageSearchNormalized) >= 0
                    readonly property bool canReorder: win.store.ready && win.store.pages.count > 1 && !isEditing && !listPanel.pageSearchActive
                    readonly property var pageItemsList: {
                        win.store.revision
                        return win.store.items ? win.store.items(pid) : []
                    }
                    readonly property int widgetCount: Array.isArray(pageItemsList) ? pageItemsList.length : 0
                    readonly property int thumbCols: win.store && win.store.canvasCols ? win.store.canvasCols : 64
                    readonly property int thumbRows: win.store && win.store.canvasRows ? win.store.canvasRows : 18
                    readonly property bool hoverEligible: rowHover.hovered && !isEditing && !pageListContainer.dragActive && !pageListContainer.settling && win.store.ready
                    readonly property bool quickActionsOpen: listPanel.quickActionsPid === pid && !isEditing && !pageListContainer.dragActive && !pageListContainer.settling && win.store.ready
                    readonly property bool hoverActionsVisible: hoverActionsShown || quickActionsOpen
                    readonly property var resolvedIcon: {
                        if (listPanel.win && listPanel.win.iconThemes) listPanel.win.iconThemes.revision
                        if (listPanel.win && listPanel.win.store) listPanel.win.store.revision
                        return listPanel.resolvePageIcon(pageRow.pageIconKey)
                    }
                    readonly property bool hasPageIcon: !!(resolvedIcon && resolvedIcon.found && resolvedIcon.source)
                    readonly property var virtualDecks: {
                        if (win && win.store) { win.store.ready; win.store.revision }
                        if (listPanel.sdRuntime) listPanel.sdRuntime.configRevision
                        return listPanel.virtualDecksForPage(pid)
                    }
                    readonly property bool subDecksCollapsed: {
                        void listPanel.collapsedSubDecksMap
                        return listPanel.isSubDecksCollapsed(pid)
                    }
                    readonly property bool subDecksExpanded: virtualDecks.length > 0 && !subDecksCollapsed
                    readonly property int subDecksHeight: subDecksExpanded
                        ? (listPanel.subSectionTopGap + virtualDecks.length * listPanel.subRowHeight + (virtualDecks.length - 1) * listPanel.subRowSpacing)
                        : 0
                    readonly property real visualShiftY: pageListContainer.dragVisualActive
                        ? PageReorder.rowShiftY(index, pageListContainer.dragFromIndex, pageListContainer.dragTargetIndex, pageListContainer.dragRowStride)
                        : 0
                    property bool hoverActionsShown: false

                    visible: matchesFilter
                    width: pageListContainer.rowWidth
                    height: matchesFilter ? (listPanel.rowHeight + subDecksHeight) : 0
                    ListView.delayRemove: ((pageListContainer.dragActive || pageListContainer.settling) && pageListContainer.dragPid === pid) || isEditing

                    HoverHandler { id: rowHover }

                    // Right-click reveals the hover action bar immediately without waiting for hoverActionsDelayMs.
                    TapHandler {
                        id: rowRightClick
                        objectName: "pageRightClick_" + pageRow.pid
                        acceptedButtons: Qt.RightButton
                        enabled: !pageRow.isEditing && !pageListContainer.dragActive && !pageListContainer.settling && win.store.ready
                        onTapped: {
                            hoverActionsTimer.stop()
                            listPanel.showQuickHoverActions(pageRow.pid)
                            pageRow.hoverActionsShown = true
                        }
                    }

                    onHoverEligibleChanged: {
                        if (!hoverEligible) {
                            hoverActionsShown = false
                            if (listPanel.quickActionsPid === pageRow.pid) listPanel.quickActionsPid = ""
                        }
                    }

                    Timer {
                        id: hoverActionsTimer
                        objectName: "pageHoverTimer_" + pageRow.pid
                        interval: listPanel.hoverActionsDelayMs
                        repeat: false
                        running: pageRow.hoverEligible && !pageRow.hoverActionsVisible
                        onTriggered: {
                            if (pageRow.hoverEligible) pageRow.hoverActionsShown = true
                        }
                    }

                    // Shiftable visual body: slides smoothly up/down to open the target slot.
                    // The dragged card stays visible in its origin slot, gently desaturated on a darker (non-black) tinted fill.
                    Item {
                        id: rowVisual
                        objectName: "pageRowVisual_" + pageRow.pid
                        z: 1
                        x: 0
                        y: pageRow.visualShiftY
                        width: pageRow.width
                        height: pageRow.height
                        opacity: pageRow.isDragged ? 0.62 : 1.0
                        layer.enabled: pageRow.isDragged
                        layer.smooth: true
                        layer.effect: MultiEffect {
                            saturation: -0.75
                            brightness: listPanel.lightChrome ? -0.05 : -0.06
                            autoPaddingEnabled: false
                        }

                        Behavior on y {
                            enabled: !pageListContainer.suppressShiftAnim
                            NumberAnimation { duration: 115; easing.type: Easing.OutCubic }
                        }

                        Item {
                            id: pageMainCard
                            width: parent.width
                            height: listPanel.rowHeight

                        StudioNavButton {
                            id: pageButton
                            objectName: "pageNav_" + pageRow.pid
                            anchors.fill: parent
                            visible: !pageRow.isEditing
                            leftPadding: 26
                            rightPadding: pageRow.hasPageIcon ? 50 : 28
                            text: pageRow.name
                            selected: pageRow.isSelected
                            background: Rectangle {
                                radius: 10
                                color: pageRow.isDragged
                                    ? (listPanel.lightChrome
                                        ? StudioPalette.mix(listPanel.editorColors.bg, listPanel.editorColors.border, 0.22)
                                        : StudioPalette.mix(listPanel.editorColors.panel, listPanel.editorColors.bg, 0.72))
                                    : pageButton.selected ? listPanel.editorColors.selected
                                    : pageButton.down ? listPanel.editorColors.pressed
                                    : pageButton.hovered ? listPanel.editorColors.hover
                                    : listPanel.editorColors.bg
                                border.width: pageButton.visualFocus && !pageRow.isDragged ? 2 : 1
                                border.color: pageRow.isDragged
                                    ? listPanel.editorColors.border
                                    : (pageButton.visualFocus || pageButton.selected)
                                        ? listPanel.editorColors.accent
                                        : pageButton.hovered ? listPanel.editorColors.border : "transparent"
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on border.color { ColorAnimation { duration: 110 } }
                            }
                            contentItem: RowLayout {
                                spacing: 8
                                // Passive live miniature layout thumbnail (uses only editorColors for palette isolation).
                                Rectangle {
                                    id: pageThumb
                                    objectName: "pageThumb_" + pageRow.pid
                                    Layout.preferredWidth: 40
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 5
                                    color: listPanel.editorColors.panel
                                    border.width: 1
                                    border.color: pageRow.isSelected ? listPanel.editorColors.accent : listPanel.editorColors.border
                                    clip: true

                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        Repeater {
                                            model: pageRow.pageItemsList.slice(0, 12)
                                            delegate: Rectangle {
                                                required property var modelData
                                                required property int index
                                                readonly property real rx: Number.isFinite(modelData && modelData.gx) ? modelData.gx : 0
                                                readonly property real ry: Number.isFinite(modelData && modelData.gy) ? modelData.gy : 0
                                                readonly property real rw: Number.isFinite(modelData && modelData.gw) ? modelData.gw : 8
                                                readonly property real rh: Number.isFinite(modelData && modelData.gh) ? modelData.gh : 6
                                                x: Math.round(rx / Math.max(1, pageRow.thumbCols) * parent.width)
                                                y: Math.round(ry / Math.max(1, pageRow.thumbRows) * parent.height)
                                                width: Math.max(3, Math.round(rw / Math.max(1, pageRow.thumbCols) * parent.width) - 1)
                                                height: Math.max(3, Math.round(rh / Math.max(1, pageRow.thumbRows) * parent.height) - 1)
                                                radius: 1.5
                                                color: index === 0 ? listPanel.editorColors.accent : listPanel.editorColors.surface
                                                opacity: index === 0 ? (pageRow.isSelected ? 0.85 : 0.55) : 0.9
                                                border.width: index === 0 ? 0 : 1
                                                border.color: listPanel.editorColors.border
                                            }
                                        }
                                        // Subtle empty-page placeholder bars.
                                        Row {
                                            visible: pageRow.widgetCount === 0
                                            anchors.centerIn: parent
                                            spacing: 3
                                            opacity: 0.35
                                            Rectangle { width: 12; height: 8; radius: 1.5; color: listPanel.editorColors.border }
                                            Rectangle { width: 10; height: 8; radius: 1.5; color: listPanel.editorColors.border }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: pageRow.name
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: pageButton.selected ? listPanel.editorColors.text : listPanel.editorColors.text
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: listPanel.trn("studio.pages.widgetCount", pageRow.widgetCount, null, pageRow.widgetCount + " widget", pageRow.widgetCount + " widgets")
                                            font.pixelSize: 11
                                            color: pageButton.selected ? listPanel.editorColors.accentText : listPanel.editorColors.muted
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            id: subDecksTogglePill
                                            objectName: "pageSubDecksToggle_" + pageRow.pid
                                            visible: pageRow.virtualDecks.length > 0
                                            Layout.alignment: Qt.AlignVCenter
                                            implicitWidth: sdPillRow.implicitWidth + 10
                                            implicitHeight: 17
                                            radius: 5
                                            color: subToggleMouse.containsMouse
                                                ? listPanel.editorColors.hover
                                                : pageRow.subDecksCollapsed
                                                    ? listPanel.editorColors.surface
                                                    : Qt.alpha(listPanel.editorColors.accent, 0.14)
                                            border.width: 1
                                            border.color: (subToggleMouse.containsMouse || !pageRow.subDecksCollapsed)
                                                ? listPanel.editorColors.accent
                                                : listPanel.editorColors.border
                                            Behavior on color { ColorAnimation { duration: 110 } }
                                            Behavior on border.color { ColorAnimation { duration: 110 } }

                                            Row {
                                                id: sdPillRow
                                                anchors.centerIn: parent
                                                spacing: 3
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: pageRow.subDecksCollapsed ? "▸" : "▾"
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: (pageRow.subDecksCollapsed && !subToggleMouse.containsMouse)
                                                        ? listPanel.editorColors.muted
                                                        : listPanel.editorColors.accentText
                                                    textFormat: Text.PlainText
                                                }
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: pageRow.virtualDecks.length + " SD"
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: (pageRow.subDecksCollapsed && !subToggleMouse.containsMouse)
                                                        ? listPanel.editorColors.muted
                                                        : listPanel.editorColors.accentText
                                                    textFormat: Text.PlainText
                                                }
                                            }

                                            MouseArea {
                                                id: subToggleMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton
                                                preventStealing: true
                                                cursorShape: Qt.PointingHandCursor
                                                onPressed: mouse => { mouse.accepted = true }
                                                onClicked: mouse => {
                                                    mouse.accepted = true
                                                    listPanel.toggleSubDecksCollapsed(pageRow.pid)
                                                }
                                            }

                                            Design.EdgeToolTip {
                                                palette: listPanel.editorColors
                                                uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                                                visible: subToggleMouse.containsMouse
                                                delay: 300
                                                text: pageRow.subDecksCollapsed
                                                    ? listPanel.tr("studio.pages.showVirtualDecks", null, "Afficher les Stream Decks virtuels")
                                                    : listPanel.tr("studio.pages.hideVirtualDecks", null, "Masquer les Stream Decks virtuels")
                                            }
                                        }
                                    }
                                }
                            }
                            onClicked: {
                                listPanel.editingPid = ""
                                listPanel.clearQuickHoverActions()
                                win.store.choosePage(pageRow.pid)
                                win.store.selectedWidget = ""
                                forceActiveFocus()
                            }
                            Keys.onPressed: event => {
                                if (activeFocus && selected && !win.store.selectedWidget)
                                    win.deleteKey(event, "page", pageRow.pid)
                            }
                        }

                        // Highlighted row backing while editing inline.
                        Rectangle {
                            anchors.fill: parent
                            visible: pageRow.isEditing
                            radius: 6
                            color: listPanel.editorColors.selected
                            border.width: 1
                            border.color: listPanel.editorColors.accent
                        }

                        // Subtle six-dot grip graphic positioned in front of the page name.
                        StudioDragGrip {
                            id: handleGraphic
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; leftMargin: 4 }
                            canReorder: pageRow.canReorder
                            active: dragHandle.containsMouse || pageRow.isDragged
                            rowHovered: rowHover.hovered
                            activeColor: listPanel.editorColors.accent
                            mutedColor: listPanel.editorColors.muted
                        }

                        // Optional page icon positioned to the right of the page title (fades out while hover actions appear).
                        Item {
                            id: pageRowIconVisual
                            objectName: "pageRowIconVisual_" + pageRow.pid
                            z: 2
                            visible: !pageRow.isEditing && pageRow.hasPageIcon && opacity > 0.01
                            anchors { right: editBtn.left; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                            width: 18
                            height: 18
                            opacity: (pageRow.hoverActionsVisible || pageListContainer.dragActive || pageListContainer.settling) ? 0.0 : 1.0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }
                            Image {
                                anchors.centerIn: parent
                                width: pageRow.resolvedIcon && !pageRow.resolvedIcon.monochrome ? 18 : 15
                                height: width
                                source: pageRow.hasPageIcon ? pageRow.resolvedIcon.source : ""
                                sourceSize: Qt.size(36, 36)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                layer.enabled: pageRowIconVisual.visible && !!(pageRow.resolvedIcon && pageRow.resolvedIcon.monochrome)
                                layer.effect: MultiEffect {
                                    colorization: 1
                                    colorizationColor: pageRow.isSelected ? listPanel.editorColors.accentText : listPanel.editorColors.text
                                    autoPaddingEnabled: false
                                }
                            }
                        }

                        // Translucent delayed hover actions overlay (shown after hoverActionsDelayMs or immediately on right-click).
                        Rectangle {
                            id: rowHoverOverlay
                            objectName: "pageHoverActions_" + pageRow.pid
                            readonly property var hoverDelayTimer: hoverActionsTimer
                            z: 3
                            anchors { right: editBtn.left; verticalCenter: parent.verticalCenter; rightMargin: 2 }
                            height: 26
                            width: overlayRow.implicitWidth + 6
                            radius: 6
                            color: listPanel.editorColors.surface
                            border.width: 1
                            border.color: listPanel.editorColors.border
                            opacity: pageRow.hoverActionsVisible ? 0.90 : 0.0
                            visible: opacity > 0.01
                            enabled: pageRow.hoverActionsVisible

                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }

                            Row {
                                id: overlayRow
                                anchors.centerIn: parent
                                spacing: 2

                                RowOverlayAction {
                                    objectName: "pageRowIcon_" + pageRow.pid
                                    iconFile: "page-icon.svg"
                                    tip: listPanel.tr("studio.pages.pickIcon", null, "Choisir l’icône de cette page")
                                    enabled: win.store.ready
                                    onClicked: listPanel.openIconPicker(pageRow.pid)
                                }
                                RowOverlayAction {
                                    objectName: "pageRowTransfer_" + pageRow.pid
                                    visible: listPanel.hasMultipleProfiles
                                    iconFile: "transfer.svg"
                                    tip: listPanel.tr("studio.pages.transferPage", null, "Copier / déplacer cette page vers un autre profil")
                                    enabled: win.store.ready && listPanel.hasMultipleProfiles
                                    onClicked: listPanel.openPageTransfer(pageRow.pid)
                                }
                                RowOverlayAction {
                                    objectName: "pageRowDuplicate_" + pageRow.pid
                                    iconFile: "page-duplicate.svg"
                                    tip: listPanel.tr("studio.pages.duplicateThis", null, "Dupliquer cette page")
                                    enabled: win.store.ready && win.store.pages.count < 32
                                    onClicked: { listPanel.clearQuickHoverActions(); listPanel.duplicatePageById(pageRow.pid) }
                                }
                                RowOverlayAction {
                                    objectName: "pageRowMoveDown_" + pageRow.pid
                                    iconFile: "arrow-down.svg"
                                    tip: listPanel.tr("studio.pages.moveThisDown", null, "Descendre cette page")
                                    enabled: win.store.ready && pageRow.index < win.store.pages.count - 1
                                    onClicked: { listPanel.clearQuickHoverActions(); if (win.store.movePageTo) win.store.movePageTo(pageRow.pid, pageRow.index + 1) }
                                }
                                RowOverlayAction {
                                    objectName: "pageRowMoveUp_" + pageRow.pid
                                    iconFile: "arrow-up.svg"
                                    tip: listPanel.tr("studio.pages.moveThisUp", null, "Monter cette page")
                                    enabled: win.store.ready && pageRow.index > 0
                                    onClicked: { listPanel.clearQuickHoverActions(); if (win.store.movePageTo) win.store.movePageTo(pageRow.pid, pageRow.index - 1) }
                                }
                                RowOverlayAction {
                                    objectName: "pageRowDelete_" + pageRow.pid
                                    iconFile: "trash.svg"
                                    tip: listPanel.tr("studio.pages.deleteThis", null, "Supprimer cette page")
                                    destructive: true
                                    enabled: win.store.ready && win.store.pages.count > 1
                                    onClicked: { listPanel.clearQuickHoverActions(); listPanel.requestDeletePageById(pageRow.pid) }
                                }
                            }
                        }

                        // Subtle inline-rename trigger icon on the right of each page name (hidden during drag).
                        Button {
                            id: editBtn
                            objectName: "pageRenameButton_" + pageRow.pid
                            z: 3
                            visible: !pageRow.isEditing && opacity > 0.01
                            enabled: win.store.ready && !pageListContainer.dragActive && !pageListContainer.settling && !pageRow.isEditing
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                            width: 24
                            height: 24
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: listPanel.tr("studio.pages.renameAccessible", { name: pageRow.name }, "Renommer la page " + pageRow.name)
                            opacity: (pageListContainer.dragActive || pageListContainer.settling) ? 0.0
                                : editBtn.hovered ? 1.0
                                : (rowHover.hovered || pageRow.isSelected) ? 0.62 : 0.24
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }
                            onClicked: listPanel.startInlineRename(pageRow.pid)

                            background: Rectangle {
                                radius: 4
                                color: editBtn.down ? listPanel.editorColors.pressed : editBtn.hovered ? listPanel.editorColors.hover : "transparent"
                            }
                            contentItem: Item {
                                Image {
                                    anchors.centerIn: parent
                                    width: 13
                                    height: 13
                                    source: Qt.resolvedUrl("icons/actions/edit.svg")
                                    sourceSize: Qt.size(26, 26)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    layer.enabled: editBtn.visible
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: editBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.muted
                                        autoPaddingEnabled: false
                                    }
                                }
                            }
                            Design.EdgeToolTip {
                                palette: listPanel.editorColors
                                uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                                id: editTip
                                visible: editBtn.hovered
                                delay: 350
                                text: listPanel.tr("studio.pages.renameTip", null, "Renommer la page")
                            }
                        }

                        // Inline TextField editing the page name directly inside the list row.
                        TextField {
                            id: inlineEditor
                            objectName: "pageInlineRenameField_" + pageRow.pid
                            visible: pageRow.isEditing
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 27; rightMargin: 30 }
                            height: 28
                            padding: 4
                            leftPadding: 6
                            rightPadding: 6
                            font.pixelSize: 13
                            color: listPanel.editorColors.text
                            selectionColor: listPanel.editorColors.accent
                            selectedTextColor: listPanel.editorColors.onAccent
                            maximumLength: 80
                            selectByMouse: true
                            background: Rectangle {
                                radius: 4
                                color: listPanel.editorColors.bg
                                border.width: 1
                                border.color: listPanel.editorColors.accent
                            }
                            onVisibleChanged: {
                                if (visible) {
                                    text = pageRow.name
                                    forceActiveFocus()
                                    selectAll()
                                }
                            }
                            onAccepted: listPanel.commitInlineRename(pageRow.pid, text)
                            onActiveFocusChanged: {
                                if (!activeFocus && pageRow.isEditing)
                                    listPanel.commitInlineRename(pageRow.pid, text)
                            }
                            Keys.onEscapePressed: event => {
                                event.accepted = true
                                listPanel.cancelInlineRename()
                            }
                        }

                        // Confirm button next to inline TextField.
                        Button {
                            id: confirmRenameBtn
                            objectName: "pageRenameConfirm_" + pageRow.pid
                            visible: pageRow.isEditing
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                            width: 24
                            height: 24
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: listPanel.tr("studio.pages.confirmRename", null, "Valider le nom de la page")
                            onClicked: listPanel.commitInlineRename(pageRow.pid, inlineEditor.text)

                            background: Rectangle {
                                radius: 4
                                color: confirmRenameBtn.down ? listPanel.editorColors.pressed : confirmRenameBtn.hovered ? listPanel.editorColors.hover : "transparent"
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
                                    layer.enabled: confirmRenameBtn.visible
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: listPanel.editorColors.accent
                                        autoPaddingEnabled: false
                                    }
                                }
                            }
                        }
                        }

                        // Parent-attached indented virtual Stream Deck sub-buttons (cannot be dragged independently)
                        Column {
                            id: subDecksCol
                            objectName: "pageVirtualDecks_" + pageRow.pid
                            visible: pageRow.subDecksExpanded
                            anchors.top: pageMainCard.bottom
                            anchors.topMargin: listPanel.subSectionTopGap
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: listPanel.subRowSpacing

                            Repeater {
                                model: pageRow.virtualDecks
                                delegate: Item {
                                    id: subDeckWrap
                                    required property var modelData
                                    required property int index
                                    width: subDecksCol.width
                                    height: listPanel.subRowHeight

                                    // Tree connector lines anchoring this sub-button visually to its parent page
                                    Rectangle {
                                        x: 11
                                        y: subDeckWrap.index === 0 ? -listPanel.subSectionTopGap : -listPanel.subRowSpacing
                                        width: 1.5
                                        height: (subDeckWrap.index === 0 ? listPanel.subSectionTopGap : listPanel.subRowSpacing)
                                            + (subDeckWrap.index < pageRow.virtualDecks.length - 1 ? subDeckWrap.height : Math.round(subDeckWrap.height * 0.5))
                                        color: subDeckBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.border
                                        opacity: subDeckBtn.hovered ? 0.9 : 0.65
                                    }
                                    Rectangle {
                                        x: 11
                                        y: Math.round(subDeckWrap.height * 0.5)
                                        width: 8
                                        height: 1.5
                                        color: subDeckBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.border
                                        opacity: subDeckBtn.hovered ? 0.9 : 0.65
                                    }

                                    Button {
                                        id: subDeckBtn
                                        objectName: "pageSubDeck_" + subDeckWrap.modelData.wid
                                        x: 19
                                        y: 0
                                        width: Math.max(40, subDeckWrap.width - 19)
                                        height: subDeckWrap.height
                                        padding: 0
                                        leftPadding: 8
                                        rightPadding: 8
                                        hoverEnabled: true
                                        focusPolicy: Qt.NoFocus
                                        enabled: !!(win.store.ready && subDeckWrap.modelData.serial)
                                        onClicked: {
                                            listPanel.editingPid = ""
                                            listPanel.clearQuickHoverActions()
                                            if (listPanel.win && typeof listPanel.win.openStreamDeckEditorFromDeck === "function") {
                                                listPanel.win.openStreamDeckEditorFromDeck(
                                                    subDeckWrap.modelData.serial,
                                                    subDeckWrap.modelData.pid
                                                )
                                            }
                                        }
                                        background: Rectangle {
                                            radius: 8
                                            color: subDeckBtn.down ? listPanel.editorColors.pressed
                                                : subDeckBtn.hovered ? listPanel.editorColors.hover
                                                : listPanel.editorColors.surface
                                            border.width: 1
                                            border.color: subDeckBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.border
                                            Behavior on color { ColorAnimation { duration: 110 } }
                                            Behavior on border.color { ColorAnimation { duration: 110 } }
                                        }
                                        contentItem: RowLayout {
                                            spacing: 6
                                            Image {
                                                Layout.preferredWidth: 13
                                                Layout.preferredHeight: 13
                                                source: Qt.resolvedUrl("icons/actions/grid.svg")
                                                sourceSize: Qt.size(26, 26)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                layer.enabled: subDeckBtn.visible
                                                layer.effect: MultiEffect {
                                                    colorization: 1
                                                    colorizationColor: subDeckBtn.hovered
                                                        ? listPanel.editorColors.accentText
                                                        : listPanel.editorColors.muted
                                                    autoPaddingEnabled: false
                                                }
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: subDeckWrap.modelData.name
                                                font.pixelSize: 12
                                                color: listPanel.editorColors.text
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                            Rectangle {
                                                visible: subDeckWrap.modelData.gridLabel.length > 0
                                                radius: 4
                                                implicitWidth: subGridTxt.implicitWidth + 8
                                                implicitHeight: 17
                                                color: listPanel.editorColors.bg
                                                border.width: 1
                                                border.color: subDeckBtn.hovered ? listPanel.editorColors.accent : listPanel.editorColors.border
                                                Text {
                                                    id: subGridTxt
                                                    anchors.centerIn: parent
                                                    text: subDeckWrap.modelData.gridLabel
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: subDeckBtn.hovered ? listPanel.editorColors.accentText : listPanel.editorColors.muted
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                        }
                                        Design.EdgeToolTip {
                                            palette: listPanel.editorColors
                                            uiScale: listPanel.win && listPanel.win.uiScale ? listPanel.win.uiScale : 1
                                            visible: subDeckBtn.hovered
                                            delay: 350
                                            text: listPanel.tr("studio.pages.editVirtualDeckTip", null, "Ouvrir la configuration de ce Stream Deck virtuel")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Stationary drag handle MouseArea above pageMainCard only (never covers sub-buttons).
                    MouseArea {
                        id: dragHandle
                        objectName: "pageDragHandle_" + pageRow.pid
                        z: 10
                        anchors { left: parent.left; top: parent.top; leftMargin: 4 }
                        height: listPanel.rowHeight
                        width: 20
                        enabled: pageRow.canReorder
                        hoverEnabled: true
                        preventStealing: true
                        acceptedButtons: Qt.LeftButton
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: mouse => {
                            const pt = dragHandle.mapToItem(pageListContainer, mouse.x, mouse.y)
                            const rowPt = dragHandle.mapToItem(pageRow, mouse.x, mouse.y)
                            pageListContainer.beginDrag(pageRow.pid, pageRow.name, pageRow.index, pt.y, rowPt.y)
                        }
                        onPositionChanged: mouse => {
                            if (!pageListContainer.dragActive) return
                            const pt = dragHandle.mapToItem(pageListContainer, mouse.x, mouse.y)
                            pageListContainer.moveDrag(pt.y)
                        }
                        onReleased: mouse => {
                            if (!pageListContainer.dragActive) return
                            const pt = dragHandle.mapToItem(pageListContainer, mouse.x, mouse.y)
                            pageListContainer.moveDrag(pt.y)
                            pageListContainer.finishDrag(true)
                        }
                        onCanceled: pageListContainer.finishDrag(false)
                    }
                }
                ScrollBar.vertical: ScrollBar {
                    id: pagesScrollBar
                    objectName: "pageListScrollBar"
                    readonly property bool canScroll: pageListContainer.listScrollable && size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    policy: pageListContainer.listScrollable ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                    visible: canScroll
                    hoverEnabled: true
                    z: 5
                    width: pageListContainer.scrollBarWidth
                    implicitWidth: pageListContainer.scrollBarWidth
                    padding: 0
                    topPadding: 2
                    bottomPadding: 2
                    minimumSize: 0.14
                    onCanScrollChanged: if (!canScroll) { pagesScrollHideTimer.stop(); scrollingRecent = false }
                    onPositionChanged: if (canScroll) { scrollingRecent = true; pagesScrollHideTimer.restart() }
                    onActiveChanged: if (active && canScroll) { scrollingRecent = true; pagesScrollHideTimer.restart() }
                    Timer {
                        id: pagesScrollHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: pagesScrollBar.scrollingRecent = false
                    }
                    contentItem: Rectangle {
                        implicitWidth: pageListContainer.scrollBarWidth
                        implicitHeight: 24
                        radius: 2.5
                        color: pagesScrollBar.pressed ? listPanel.editorColors.accent : listPanel.editorColors.muted
                        opacity: !pagesScrollBar.shown ? 0.0 : pagesScrollBar.pressed ? 0.68 : pagesScrollBar.hovered ? 0.50 : 0.30
                        Behavior on opacity {
                            NumberAnimation {
                                duration: pagesScrollBar.shown ? 110 : 240
                                easing.type: pagesScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                            }
                        }
                    }
                    background: Rectangle {
                        implicitWidth: pageListContainer.scrollBarWidth
                        radius: 2.5
                        color: "transparent"
                    }
                }
            }

            // Complete translucent (~55%) floating button image with grip, miniature layout thumbnail, title, widget count & icon.
            Rectangle {
                id: dragGhost
                objectName: "pageDragGhost"
                z: 20
                visible: pageListContainer.dragVisualActive
                width: pageListContainer.rowWidth
                height: listPanel.rowHeight
                transformOrigin: Item.Center
                radius: 10
                color: pageListContainer.dragSelected ? listPanel.editorColors.selected : listPanel.editorColors.surface
                border.width: 1.5
                border.color: listPanel.editorColors.accent
                opacity: 0.0
                scale: 1.0

                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 10; topMargin: 4; bottomMargin: 4 }
                    spacing: 8

                    Item {
                        Layout.preferredWidth: 14
                        Layout.fillHeight: true
                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            rowSpacing: 3
                            columnSpacing: 3
                            Repeater {
                                model: 6
                                Rectangle {
                                    width: 2
                                    height: 2
                                    radius: 1
                                    color: listPanel.editorColors.accent
                                }
                            }
                        }
                    }

                    Rectangle {
                        objectName: "pageDragGhostThumb"
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 28
                        Layout.alignment: Qt.AlignVCenter
                        radius: 5
                        color: listPanel.editorColors.panel
                        border.width: 1
                        border.color: pageListContainer.dragSelected ? listPanel.editorColors.accent : listPanel.editorColors.border
                        clip: true

                        Item {
                            anchors.fill: parent
                            anchors.margins: 3
                            Repeater {
                                model: pageListContainer.dragItemsList.slice(0, 12)
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property real rx: Number.isFinite(modelData && modelData.gx) ? modelData.gx : 0
                                    readonly property real ry: Number.isFinite(modelData && modelData.gy) ? modelData.gy : 0
                                    readonly property real rw: Number.isFinite(modelData && modelData.gw) ? modelData.gw : 8
                                    readonly property real rh: Number.isFinite(modelData && modelData.gh) ? modelData.gh : 6
                                    x: Math.round(rx / Math.max(1, pageListContainer.dragThumbCols) * parent.width)
                                    y: Math.round(ry / Math.max(1, pageListContainer.dragThumbRows) * parent.height)
                                    width: Math.max(3, Math.round(rw / Math.max(1, pageListContainer.dragThumbCols) * parent.width) - 1)
                                    height: Math.max(3, Math.round(rh / Math.max(1, pageListContainer.dragThumbRows) * parent.height) - 1)
                                    radius: 1.5
                                    color: index === 0 ? listPanel.editorColors.accent : listPanel.editorColors.surface
                                    opacity: index === 0 ? (pageListContainer.dragSelected ? 0.85 : 0.55) : 0.9
                                    border.width: index === 0 ? 0 : 1
                                    border.color: listPanel.editorColors.border
                                }
                            }
                            Row {
                                visible: pageListContainer.dragWidgetCount === 0
                                anchors.centerIn: parent
                                spacing: 3
                                opacity: 0.35
                                Rectangle { width: 12; height: 8; radius: 1.5; color: listPanel.editorColors.border }
                                Rectangle { width: 10; height: 8; radius: 1.5; color: listPanel.editorColors.border }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: pageListContainer.dragName
                            color: listPanel.editorColors.text
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Text {
                            Layout.fillWidth: true
                            text: listPanel.trn("studio.pages.widgetCount", pageListContainer.dragWidgetCount, null, pageListContainer.dragWidgetCount + " widget", pageListContainer.dragWidgetCount + " widgets")
                            color: pageListContainer.dragSelected ? listPanel.editorColors.accentText : listPanel.editorColors.muted
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }

                    Item {
                        objectName: "pageDragGhostIcon"
                        visible: pageListContainer.dragHasIcon
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        Layout.alignment: Qt.AlignVCenter
                        Image {
                            anchors.centerIn: parent
                            width: pageListContainer.dragResolvedIcon && !pageListContainer.dragResolvedIcon.monochrome ? 18 : 15
                            height: width
                            source: pageListContainer.dragHasIcon ? pageListContainer.dragResolvedIcon.source : ""
                            sourceSize: Qt.size(36, 36)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: dragGhost.visible && pageListContainer.dragHasIcon && !!(pageListContainer.dragResolvedIcon && pageListContainer.dragResolvedIcon.monochrome)
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: pageListContainer.dragSelected ? listPanel.editorColors.accentText : listPanel.editorColors.text
                                autoPaddingEnabled: false
                            }
                        }
                    }
                }
            }

            ParallelAnimation {
                id: dragStartAnim
                NumberAnimation {
                    target: dragGhost
                    property: "opacity"
                    to: 0.55
                    duration: 100
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: dragGhost
                    property: "scale"
                    from: 1.0
                    to: 0.94
                    duration: 150
                    easing.type: Easing.OutBack
                    easing.overshoot: 2.2
                }
            }

            ParallelAnimation {
                id: settleAnim
                NumberAnimation {
                    id: settleYAnim
                    target: dragGhost
                    property: "y"
                    duration: 120
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: dragGhost
                    property: "scale"
                    to: 1.0
                    duration: 140
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.8
                }
                NumberAnimation {
                    target: dragGhost
                    property: "opacity"
                    to: 1.0
                    duration: 110
                    easing.type: Easing.OutCubic
                }
                onFinished: pageListContainer.completeSettle()
            }
        }
        StudioButton {
            objectName: "footerNewPageButton"
            Layout.fillWidth: true
            implicitHeight: 34
            text: "+ " + listPanel.tr("studio.pages.newPage", null, "Nouvelle page")
            enabled: win.store.ready && win.store.pages.count < 32
            onClicked: listPanel.createPage(false)
        }
        StudioButton {
            Layout.fillWidth: true
            implicitHeight: 32
            objectName: "monitoringPageButton"
            text: listPanel.tr("studio.pages.addMonitoring", null, "+ Exemple Monitoring")
            enabled: win.store.ready
            onClicked: listPanel.createPage(true)
        }
        // Quick navigation footer card (inspired by ui.png bottom toggle card, wired to real wrapPages global option).
        Rectangle {
            id: wrapSwipeCard
            objectName: "pageListWrapSwipeCard"
            visible: !!(win && win.globalStore && win.globalStore.globalSettings)
            Layout.fillWidth: true
            implicitHeight: 42
            radius: 10
            color: listPanel.editorColors.bg
            border.width: 1
            border.color: wrapSwipeSwitch.checked ? listPanel.editorColors.accent : listPanel.editorColors.border

            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                spacing: 8
                Image {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    source: Qt.resolvedUrl("icons/actions/swipe.svg")
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: visible
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: wrapSwipeSwitch.checked ? listPanel.editorColors.accentText : listPanel.editorColors.muted
                        autoPaddingEnabled: false
                    }
                }
                StudioSwitch {
                    id: wrapSwipeSwitch
                    objectName: "pageListWrapSwipeSwitch"
                    Layout.fillWidth: true
                    implicitHeight: 34
                    font.pixelSize: 12
                    text: listPanel.tr("studio.pages.wrapSwipeToggle", null, "Boucler le swipe")
                    enabled: !!(win && win.globalStore && win.globalStore.ready)
                    checked: {
                        if (!win || !win.globalStore) return false
                        win.globalStore.revision
                        return !!(win.globalStore.globalSettings && win.globalStore.globalSettings.wrapPages)
                    }
                    onToggled: if (win && win.globalStore && win.globalStore.setGlobal) win.globalStore.setGlobal("wrapPages", checked)
                }
            }
        }
    }
}

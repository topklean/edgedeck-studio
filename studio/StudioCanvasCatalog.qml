import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import "../core/Layout.js" as LayoutLogic
import "../core/CanvasDrag.js" as CanvasDrag
import "../design/Tokens.js" as Tokens
import "../widgets"
import "../widgets/ObsScene.js" as ObsScene
import "../widgets/ObsSource.js" as ObsSource
import "../widgets/ObsFilter.js" as ObsFilter
import "../widgets/ObsMacro.js" as ObsMacro
import "../widgets/GroupFrame.js" as GroupFrame
import "../modules/audio/waveform" as Wave
import "../modules/audio/waveform/Waveform.js" as Waveform
import "StudioPalette.js" as StudioPalette

ColumnLayout {
    id: canvasPanel
    readonly property var editorColors: StudioPalette.forItem(canvasPanel)
    required property var win
    required property real viewportHeight
    function brandIcon(kind) {
        if (["favorites", "twitch_favorites", "twitch", "chat", "viewers", "peak", "average", "duration", "streamtitle"].includes(kind))
            return "icons/brands/twitch.svg"
        if (["obs_scene", "obs_source", "obs_source_show", "obs_source_hide", "obs_filter_show", "obs_filter_hide", "obs_filter_toggle", "obs_macro", "stream_status"].includes(kind))
            return "icons/brands/obs.svg"
        if (kind === "packages_updates")
            return "icons/brands/archlinux.svg"
        if (["service_state", "services_failed", "journal_errors"].includes(kind))
            return "icons/brands/systemd.svg"
        return ""
    }
    function categoryIconInfo(group) {
        switch (group) {
        case "Tout": return {path: "icons/categories/all.svg", brand: false}
        case "CPU": return {path: "icons/categories/cpu.svg", brand: false}
        case "RAM": return {path: "icons/categories/ram.svg", brand: false}
        case "GPU": return {path: "icons/categories/gpu.svg", brand: false}
        case "Stockage": return {path: "icons/categories/storage.svg", brand: false}
        case "Réseau": return {path: "icons/categories/network.svg", brand: false}
        case "Matériel": return {path: "icons/categories/hardware.svg", brand: false}
        case "Linux": return {path: "icons/categories/linux.svg", brand: false}
        case "Monitoring": return {path: "icons/categories/monitoring.svg", brand: false}
        case "Système": return {path: "icons/categories/system.svg", brand: false}
        case "Audio": return {path: "icons/categories/audio.svg", brand: false}
        case "Twitch": return {path: "icons/brands/twitch.svg", brand: true}
        case "Streaming": return {path: "icons/categories/streaming.svg", brand: false}
        case "OBS": return {path: "icons/brands/obs.svg", brand: true}
        case "Multimédia": return {path: "icons/categories/media.svg", brand: false}
        case "Utilitaires": return {path: "icons/categories/utilities.svg", brand: false}
        default: return {path: "", brand: false}
        }
    }
    readonly property var categoryEntries: {
        const list = win && win.store && Array.isArray(win.store.catalog) ? win.store.catalog : []
        const order = []
        const counts = Object.create(null)
        for (const item of list) {
            const g = item.group
            if (!(g in counts)) { order.push(g); counts[g] = 0 }
            counts[g]++
        }
        const allInfo = categoryIconInfo("Tout")
        const entries = [{name: "", label: "Tout (" + list.length + ")", count: list.length, icon: allInfo.path, brand: allInfo.brand}]
        for (const g of order) {
            const info = categoryIconInfo(g)
            entries.push({name: g, label: g + " (" + counts[g] + ")", count: counts[g], icon: info.path, brand: info.brand})
        }
        return entries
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
        preview.resetDragVisual()
    }
    Connections {
        target: win.store
        function onCurrentPageChanged() {
            canvasPanel.editingPageTitle = false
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

    Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumWidth:0; spacing:8
    RowLayout {
        id: canvasTitleRow
        Layout.fillWidth:true
        spacing: 4
        StudioHeading {
            objectName: "canvasPageTitle"
            visible: !canvasPanel.editingPageTitle
            Layout.fillWidth: false
            Layout.maximumWidth: Math.max(80, canvasTitleRow.width - 190)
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
            Accessible.name: "Renommer la page"
            opacity: canvasRenameBtn.hovered ? 1.0 : 0.62
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }
            onClicked: canvasPanel.startPageTitleEdit()
            background: Rectangle {
                radius: 4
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
                text: "Renommer la page"
                background: Rectangle {
                    color: canvasPanel.editorColors.panel
                    border.width: 1
                    border.color: canvasPanel.editorColors.border
                    radius: 5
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
            Layout.preferredWidth: 220
            Layout.maximumWidth: 320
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
                radius: 5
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
            Accessible.name: "Valider le titre de la page"
            onClicked: canvasPanel.commitPageTitleEdit(canvasTitleField.text)
            background: Rectangle {
                radius: 4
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
        Item { Layout.fillWidth: true }
        Text { text:"2560 × 720 · " + preview.gridCols + " × " + preview.gridRows; color:canvasPanel.editorColors.muted; font.pixelSize:12; textFormat:Text.PlainText }
    }
    // Shortcut toolbar above the canvas preview: undo/redo, delete selection, grid magnet snap and grid size.
    RowLayout {
        id: canvasShortcutBar
        objectName: "canvasShortcutBar"
        Layout.fillWidth: true
        spacing: 6

        CanvasToolButton {
            objectName: "canvasUndoButton"
            iconFile: "undo.svg"
            enabled: win.store.ready && !!win.store.canUndo
            tip: win.store.canUndo ? "Annuler (" + win.store.undoCount + "/10) · Ctrl+Z" : "Annuler · Ctrl+Z"
            onClicked: win.undoAction()
        }

        CanvasToolButton {
            objectName: "canvasRedoButton"
            iconFile: "redo.svg"
            enabled: win.store.ready && !!win.store.canRedo
            tip: win.store.canRedo ? "Refaire (" + win.store.redoCount + "/10) · Ctrl+Shift+Z" : "Refaire · Ctrl+Shift+Z"
            onClicked: win.redoAction()
        }

        Rectangle {
            width: 1
            height: 18
            color: canvasPanel.editorColors.border
            opacity: 0.7
        }

        CanvasToolButton {
            objectName: "canvasDeleteWidgetButton"
            iconFile: "trash.svg"
            destructive: true
            enabled: win.selectedCount > 0 && win.store.ready
            tip: win.selectedCount > 1 ? "Supprimer les " + win.selectedCount + " widgets sélectionnés (Suppr)" : "Supprimer le widget sélectionné (Suppr)"
            onClicked: win.requestSelectionDeletion()
        }

        Rectangle {
            width: 1
            height: 18
            color: canvasPanel.editorColors.border
            opacity: 0.7
        }

        CanvasToolButton {
            objectName: "canvasSnapToggleButton"
            iconFile: "magnet.svg"
            active: !win || win.canvasSnapToGrid !== false
            tip: active ? "Aimant de grille activé (cliquer pour placement libre)" : "Aimant de grille désactivé (cliquer pour magnétiser)"
            onClicked: if (win && typeof win.canvasSnapToGrid === "boolean") win.canvasSnapToGrid = !win.canvasSnapToGrid
        }

        Rectangle {
            width: 1
            height: 18
            color: canvasPanel.editorColors.border
            opacity: 0.7
        }

        RowLayout {
            id: gridSizeSelector
            objectName: "canvasGridSizeSelector"
            spacing: 4

            Image {
                width: 14
                height: 14
                source: Qt.resolvedUrl("icons/actions/grid.svg")
                sourceSize: Qt.size(28, 28)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: canvasPanel.editorColors.muted
                    autoPaddingEnabled: false
                }
            }

            GridSizeChip {
                sizeKey: "half"
                labelText: "÷2"
                tip: "Taille de grille divisée par 2 (128 × 36)"
            }
            GridSizeChip {
                sizeKey: "normal"
                labelText: "1×"
                tip: "Taille de grille actuelle (64 × 18)"
            }
            GridSizeChip {
                sizeKey: "double"
                labelText: "×2"
                tip: "Taille de grille multipliée par 2 (32 × 9)"
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            objectName: "canvasSnapStatus"
            text: (!win || win.canvasSnapToGrid !== false) ? "Aimant actif" : "Placement libre"
            color: (!win || win.canvasSnapToGrid !== false) ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.muted
            font.pixelSize: 11
            textFormat: Text.PlainText
        }
    }
    StudioSection { theme: canvasPanel.editorColors;
        id:previewFrame; Layout.fillWidth:true; Layout.preferredHeight:Math.min(width*18/64+16,canvasPanel.viewportHeight*.43)
        Rectangle {
            id:preview; anchors.centerIn:parent; width:Math.max(1,Math.min(parent.width-16,(parent.height-16)*64/18)); height:width*18/64; color:win.store.theme.bg; clip:true
            property real cell: width/64
            property real cellY:height/18
            readonly property string gridSizeKey: win && win.effectiveCanvasGridSize ? win.effectiveCanvasGridSize : "half"
            readonly property real gridStep: win && win.canvasGridStep ? win.canvasGridStep : 0.5
            readonly property real snapStep: win && win.effectiveSnapStep ? win.effectiveSnapStep : 0.5
            readonly property int gridCols: Math.round(64 / gridStep)
            readonly property int gridRows: Math.round(18 / gridStep)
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
                let minX = 64, minY = 18, maxX = 0, maxY = 0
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
                dragMaxOffsetX = (64 - maxX) * cell
                dragMinOffsetY = -minY * cellY
                dragMaxOffsetY = (18 - maxY) * cellY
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
                const plan = CanvasDrag.resolveDrag(dragOriginsList, dragBasePageItems, rawCellDx, rawCellDy, snapStep)
                if (!plan) return
                pendingDragPlan = plan
                dragTargetRects = plan.moving
                const pMap = {}
                for (let i = 0; i < plan.pushed.length; ++i) {
                    const p = plan.pushed[i]
                    pMap[p.wid] = {gx: p.gx, gy: p.gy}
                }
                dragPushedMap = pMap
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
            function hitResizeHandle(px, py) {
                if (win.store.selectedWidgets.length !== 1 || !win.store.selectedWidget) return null
                const w = win.store.widget(win.store.selectedWidget)
                if (!w || w.pid !== win.store.currentPage) return null
                const bx = w.gx * cell, by = w.gy * cellY
                const bw = w.gw * cell, bh = w.gh * cellY
                const hw = Math.max(12, Math.min(18, bw / 3))
                const hh = Math.max(12, Math.min(18, bh / 3))
                if (px >= bx + bw - hw && px <= bx + bw && py >= by + bh - hh && py <= by + bh)
                    return {wid: w.wid, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh}
                return null
            }
            Repeater {
                model: preview.gridCols + 1
                Rectangle {
                    required property int index
                    x: index * preview.cell * preview.gridStep
                    width: 1
                    height: preview.height
                    color: win.store.theme.border
                    opacity: preview.gridStep < 1 ? (index % 2 === 0 ? 0.24 : 0.11) : 0.22
                }
            }
            Repeater {
                model: preview.gridRows + 1
                Rectangle {
                    required property int index
                    y: index * preview.cellY * preview.gridStep
                    height: 1
                    width: preview.width
                    color: win.store.theme.border
                    opacity: preview.gridStep < 1 ? (index % 2 === 0 ? 0.24 : 0.11) : 0.22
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
                    readonly property bool graphical: !!widgetSpec && !!(widgetSpec.monitor || widgetSpec.summary || widgetSpec.media || widgetSpec.kind === "twitch_favorites" || widgetSpec.kind === "audio_waveform" || widgetSpec.kind === "stream_status" || widgetSpec.kind === "group_frame" || widgetSpec.kind === "obs_scene" || widgetSpec.kind === "obs_source" || widgetSpec.kind === "obs_source_show" || widgetSpec.kind === "obs_source_hide" || widgetSpec.kind === "obs_filter_show" || widgetSpec.kind === "obs_filter_hide" || widgetSpec.kind === "obs_filter_toggle" || widgetSpec.kind === "obs_macro")
                    Loader {
                        id: livePreview
                        active: win.pagesTab && block.visible && block.graphical && win.visible
                        width:Math.max(1,block.gw*20-4); height:Math.max(1,block.gh*20-4)
                        scale:block.width/(block.gw*20); transformOrigin:Item.TopLeft
                        x:2*scale; y:2*scale
                        enabled:false
                        sourceComponent: block.kind === "audio_waveform" ? waveformPreview : block.kind === "twitch_favorites" ? favoritesPreview : block.kind === "stream_status" ? streamStatusPreview : block.kind === "group_frame" ? groupFramePreview : block.kind === "obs_scene" ? obsScenePreview : ObsSource.isSourceKind(block.kind) ? obsSourcePreview : ObsFilter.isFilterKind(block.kind) ? obsFilterPreview : block.kind === "obs_macro" ? obsMacroPreview : block.widgetSpec && block.widgetSpec.media ? mediaPreview : block.widgetSpec && block.widgetSpec.summary ? summaryPreview : metricPreview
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
                            theme:win.store.theme; label:block.label; preview:true
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:obsScenePreview
                        ObsSceneWidget {
                            theme:win.store.theme; label:block.label; titleVAlign:block.titleVAlign; preview:true
                            preferencesJson:{win.store.revision;return ObsScene.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsSourcePreview
                        ObsSourceWidget {
                            theme:win.store.theme; label:block.label; titleVAlign:block.titleVAlign; preview:true
                            actionMode:ObsSource.actionModeFor(block.kind)
                            preferencesJson:{win.store.revision;return ObsSource.effective(win.store,block.wid,block.kind)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsFilterPreview
                        ObsFilterWidget {
                            theme:win.store.theme; label:block.label; titleVAlign:block.titleVAlign; preview:true
                            actionMode:ObsFilter.actionModeFor(block.kind)
                            preferencesJson:{win.store.revision;return ObsFilter.effective(win.store,block.wid,block.kind)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsMacroPreview
                        ObsMacroWidget {
                            theme:win.store.theme; widgetId:block.wid; label:block.label; titleVAlign:block.titleVAlign; preview:true
                            preferencesJson:{win.store.revision;return ObsMacro.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:waveformPreview
                        Wave.AudioWaveformWidget {
                            theme:win.store.theme; label:block.label; preview:true
                            preferencesJson:{win.store.revision;let w=win.store.widget(block.wid);return w?Waveform.effective(win.store,w.wid,w.waveformPrefs):"{}"}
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
                            theme:win.store.theme; label:block.label; preview:true
                            preferencesJson:{win.store.revision;let w=win.store.widget(block.wid);return w?w.favoritePrefs:"{}"}
                        }
                    }
                    Component {
                        id:mediaPreview
                        MediaWidget {
                            theme:win.store.theme; media:win.service.mediaService; kind:block.kind; label:block.label; preview:true
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:metricPreview
                        MonitorWidget {
                            theme:win.store.theme; service:win.service; spec:block.widgetSpec
                            options:{win.store.revision;return win.store.monitorOptionsFor(block.wid)}
                            customTitle:block.label
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                            demoValue: win.store.monitorSimulationPreview && win.store.monitorSimulationPreview.wid === block.wid ? win.store.monitorSimulationPreview.value : null
                        }
                    }
                    Component {
                        id:summaryPreview
                        MonitorSummary {
                            theme:win.store.theme; service:win.service; spec:block.widgetSpec
                            options:{win.store.revision;return win.store.monitorOptionsFor(block.wid)}
                            customTitle:block.label
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Text {
                        visible:!block.graphical
                        anchors.fill:parent; anchors.margins:5; text:block.label||win.store.spec(block.kind).name
                        color:win.store.theme.text; font.pixelSize:13; fontSizeMode:Text.Fit; minimumPixelSize:7
                        wrapMode:Text.Wrap
                        verticalAlignment: block.titleVAlign === "top" ? Text.AlignTop : block.titleVAlign === "bottom" ? Text.AlignBottom : Text.AlignVCenter
                        horizontalAlignment:Text.AlignHCenter; textFormat:Text.PlainText
                    }
                    Rectangle {
                        anchors.fill:parent
                        color: block.isSelected ? Qt.rgba(canvasPanel.editorColors.accent.r, canvasPanel.editorColors.accent.g, canvasPanel.editorColors.accent.b, 0.12) : "transparent"
                        radius:3
                        border.width:block.isSelected?2:0
                        border.color:canvasPanel.editorColors.accent
                    }
                    Rectangle {
                        width:Math.min(16,block.width/3); height:Math.min(16,block.height/3); anchors.right:parent.right; anchors.bottom:parent.bottom
                        color:win.store.theme.accent; radius:2; visible:block.isSingleSelected
                    }
                }
            }
            // Unified canvas mouse handler: coordinates stay anchored on `preview` so dragging/resizing
            // never stops when the pointer moves fast or leaves the widget bounds.
            MouseArea {
                id: canvasMouse
                objectName: "studioCanvasMouse"
                anchors.fill: parent
                z: 40
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                preventStealing: true
                property string mode: "" // "drag", "resize", "marquee", "modifier"
                property point origin: Qt.point(0, 0)
                property string targetWid: ""
                property real ox: 0; property real oy: 0; property real ow: 0; property real oh: 0
                property bool multiDrag: false
                property bool didMove: false
                property var groupOrigins: []
                property bool additive: false
                property var baseSelection: []
                property int hoverCursor: Qt.ArrowCursor

                cursorShape: mode === "resize" ? Qt.SizeFDiagCursor
                    : mode === "drag" ? Qt.SizeAllCursor
                    : mode === "marquee" ? Qt.CrossCursor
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

                function updateMarquee(mx, my) {
                    const cx = Math.max(0, Math.min(preview.width, mx))
                    const cy = Math.max(0, Math.min(preview.height, my))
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

                onPressed: mouse => {
                    canvasMouse.forceActiveFocus()
                    if (preview.dragSettling) {
                        canvasSettleAnim.stop()
                        preview.finishDragSettle()
                    }
                    origin = Qt.point(mouse.x, mouse.y)
                    didMove = false
                    multiDrag = false
                    groupOrigins = []
                    targetWid = ""

                    const resizeHit = preview.hitResizeHandle(mouse.x, mouse.y)
                    if (resizeHit && !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) {
                        mode = "resize"
                        targetWid = resizeHit.wid
                        ox = resizeHit.gx; oy = resizeHit.gy; ow = resizeHit.gw; oh = resizeHit.gh
                        return
                    }

                    const hit = preview.hitWidgetAt(mouse.x, mouse.y)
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
                    origin = Qt.point(Math.max(0, Math.min(preview.width, mouse.x)), Math.max(0, Math.min(preview.height, mouse.y)))
                    additive = !!(mouse.modifiers & Qt.ControlModifier)
                    baseSelection = additive ? win.store.selectedWidgets.slice() : []
                    preview.marqueeActive = false
                    preview.marqueeX = origin.x
                    preview.marqueeY = origin.y
                    preview.marqueeW = 0
                    preview.marqueeH = 0
                }

                onPositionChanged: mouse => {
                    if (!pressed) {
                        if (preview.hitResizeHandle(mouse.x, mouse.y)) hoverCursor = Qt.SizeFDiagCursor
                        else if (preview.hitWidgetAt(mouse.x, mouse.y)) hoverCursor = Qt.SizeAllCursor
                        else hoverCursor = Qt.ArrowCursor
                        return
                    }
                    const pxDx = mouse.x - origin.x
                    const pxDy = mouse.y - origin.y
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
                        const newW = LayoutLogic.roundGrid(ow + pxDx / preview.cell, preview.snapStep)
                        const newH = LayoutLogic.roundGrid(oh + pxDy / preview.cellY, preview.snapStep)
                        win.store.setGeometry(targetWid, ox, oy, newW, newH, false)
                    } else if (mode === "marquee") {
                        if (!preview.marqueeActive && (pxDx * pxDx + pxDy * pxDy >= 16))
                            preview.marqueeActive = true
                        if (preview.marqueeActive) updateMarquee(mouse.x, mouse.y)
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
                    mode = ""
                    multiDrag = false
                    groupOrigins = []
                    targetWid = ""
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
    }
    StudioHeading { theme: canvasPanel.editorColors; text:"CATALOGUE DE WIDGETS" }
    RowLayout {
        Layout.fillWidth:true
        TextField { id:filter; Layout.fillWidth:true; implicitHeight:36; font.pixelSize:14; placeholderText:"Filtrer le catalogue…" }
        ComboBox {
            id:categoryFilter
            objectName:"catalogCategoryFilter"
            Layout.preferredWidth:225
            implicitHeight:36
            readonly property real menuZoom: Math.max(.75, Math.min(2, win && Number.isFinite(win.uiScale) ? win.uiScale : 1))
            model: canvasPanel.categoryEntries
            textRole: "label"
            readonly property var currentEntry: currentIndex >= 0 && currentIndex < canvasPanel.categoryEntries.length ? canvasPanel.categoryEntries[currentIndex] : canvasPanel.categoryEntries[0]
            readonly property string selectedGroup: currentEntry ? currentEntry.name : ""
            font.pixelSize:15
            leftPadding:10; rightPadding:30
            contentItem: RowLayout {
                spacing: 8
                Item {
                    visible: !!categoryFilter.currentEntry && categoryFilter.currentEntry.icon.length > 0
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                    Layout.alignment: Qt.AlignVCenter
                    Image {
                        anchors.fill: parent
                        source: categoryFilter.currentEntry && categoryFilter.currentEntry.icon ? Qt.resolvedUrl(categoryFilter.currentEntry.icon) : ""
                        sourceSize: Qt.size(28, 28)
                        fillMode: Image.PreserveAspectFit; smooth: true
                        opacity: categoryFilter.currentEntry && categoryFilter.currentEntry.brand ? 1.0 : 0.85
                        layer.enabled: !(categoryFilter.currentEntry && categoryFilter.currentEntry.brand)
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: categoryFilter.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                            autoPaddingEnabled: false
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    text: categoryFilter.currentEntry ? categoryFilter.currentEntry.label : ""
                    font.pixelSize: categoryFilter.font.pixelSize
                    color: categoryFilter.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                    textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                }
            }
            indicator: Item {
                width: 14; height: 14
                x: categoryFilter.width - width - 10; y: (categoryFilter.height - height) / 2
                rotation: categoryFilter.popup.visible ? 180 : 0
                Rectangle { x: 2; y: 6; width: 7; height: 1.5; radius: 1; rotation: 45; color: canvasPanel.editorColors.muted }
                Rectangle { x: 6; y: 6; width: 7; height: 1.5; radius: 1; rotation: -45; color: canvasPanel.editorColors.muted }
            }
            background: StudioControlBackground {
                owner: categoryFilter
                ink: canvasPanel.editorColors
                focused: categoryFilter.activeFocus || categoryFilter.popup.visible
            }
            delegate: ItemDelegate {
                id: catOption
                required property int index
                required property var modelData
                objectName: "catalogCategoryOption-" + index
                width: Math.max(0, catMenu.availableWidth - catMenu.scrollWidth)
                implicitHeight: catMenu.rowHeight
                height: implicitHeight
                padding: Math.round(10 * categoryFilter.menuZoom)
                font.pixelSize: Math.round(categoryFilter.font.pixelSize * categoryFilter.menuZoom)
                text: modelData.label
                highlighted: categoryFilter.highlightedIndex === index
                readonly property bool chosen: categoryFilter.currentIndex === index
                readonly property real glyphSize: Math.round(18 * categoryFilter.menuZoom)
                readonly property color itemInk: chosen || highlighted ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.text
                contentItem: RowLayout {
                    spacing: Math.round(8 * categoryFilter.menuZoom)
                    Item {
                        visible: !!catOption.modelData && catOption.modelData.icon.length > 0
                        Layout.preferredWidth: catOption.glyphSize
                        Layout.preferredHeight: catOption.glyphSize
                        Layout.alignment: Qt.AlignVCenter
                        Image {
                            anchors.fill: parent
                            source: catOption.modelData && catOption.modelData.icon ? Qt.resolvedUrl(catOption.modelData.icon) : ""
                            sourceSize: Qt.size(32, 32)
                            fillMode: Image.PreserveAspectFit; smooth: true
                            opacity: catOption.modelData && catOption.modelData.brand ? 1.0 : 0.85
                            layer.enabled: !(catOption.modelData && catOption.modelData.brand)
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: catOption.itemInk
                                autoPaddingEnabled: false
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        text: catOption.text
                        font.pixelSize: catOption.font.pixelSize
                        font.bold: catOption.chosen
                        textFormat: Text.PlainText
                        color: catOption.itemInk
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    Text {
                        id: catCheck
                        visible: catOption.chosen
                        text: "✓"
                        font.pixelSize: catOption.font.pixelSize
                        color: canvasPanel.editorColors.accentText
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                background: Rectangle {
                    radius: 4
                    color: catOption.chosen || catOption.highlighted ? canvasPanel.editorColors.selected : catOption.down ? canvasPanel.editorColors.bg : canvasPanel.editorColors.panel
                }
            }
            popup: Popup {
                id: catMenu
                objectName: "catalogCategoryMenu"
                popupType: Popup.Item
                readonly property real rowHeight: Math.round(Tokens.studioAudioOptionHeight * categoryFilter.menuZoom)
                readonly property real scrollWidth: Math.round(10 * categoryFilter.menuZoom)
                readonly property var hostWindow: categoryFilter.Window.window
                margins: 6
                padding: 2
                y: categoryFilter.height - 1
                width: Math.max(0, Math.min(categoryFilter.width * categoryFilter.menuZoom, hostWindow ? hostWindow.width - 2 * margins : categoryFilter.width * categoryFilter.menuZoom))
                height: Math.max(0, Math.min(rowHeight * Math.min(categoryFilter.count, 9) + 2 * padding,
                                          hostWindow ? hostWindow.height - 2 * margins : rowHeight * 9 + 2 * padding))
                contentItem: ListView {
                    clip: true
                    model: categoryFilter.delegateModel
                    currentIndex: categoryFilter.highlightedIndex
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {
                        width: catMenu.scrollWidth
                        policy: ScrollBar.AsNeeded
                        minimumSize: .12
                        contentItem: Rectangle { implicitWidth: catMenu.scrollWidth; radius: 3; color: canvasPanel.editorColors.muted }
                        background: Rectangle { radius: 3; color: canvasPanel.editorColors.surface }
                    }
                }
                background: Rectangle { radius: 6; color: canvasPanel.editorColors.panel; border.color: canvasPanel.editorColors.border }
            }
        }
    }
    ScrollView {
        id:catalogScroll; Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:0; Layout.preferredHeight:200; clip:true; contentWidth:availableWidth
        GridLayout {
            width:catalogScroll.availableWidth; columns:Math.max(1,Math.floor(width/185)); columnSpacing:6; rowSpacing:6
            Repeater {
                model:win.store.catalog.filter(c=>(!categoryFilter.selectedGroup||c.group===categoryFilter.selectedGroup)&&(c.name+" "+c.group).toLowerCase().indexOf(filter.text.toLowerCase())>=0)
                Button {
                    id:catalogCard
                    required property var modelData
                    readonly property string iconRelPath: canvasPanel.brandIcon(catalogCard.modelData.kind)
                    readonly property string watermarkRelPath: iconRelPath.length === 0 ? canvasPanel.categoryIconInfo(catalogCard.modelData.group).path : ""
                    Layout.fillWidth:true; Layout.preferredHeight:68; Layout.minimumWidth:0
                    text:modelData.name+"\n"+modelData.group; font.pixelSize:12
                    hoverEnabled:true
                    Accessible.name:"Ajouter " + modelData.name
                    onClicked:canvasPanel.addCatalogWidget(modelData.kind)
                    contentItem:RowLayout {
                        spacing:8
                        Image {
                            visible:catalogCard.iconRelPath.length > 0
                            source:catalogCard.iconRelPath ? Qt.resolvedUrl(catalogCard.iconRelPath) : ""
                            sourceSize:Qt.size(32,32)
                            Layout.preferredWidth:22; Layout.preferredHeight:22
                            Layout.alignment:Qt.AlignVCenter
                            fillMode:Image.PreserveAspectFit; smooth:true
                        }
                        ColumnLayout {
                            Layout.fillWidth:true; Layout.minimumWidth:0; spacing:3
                            Text { Layout.fillWidth:true; text:catalogCard.modelData.name; font.pixelSize:13; font.bold:true; color:canvasPanel.editorColors.text; elide:Text.ElideRight; textFormat:Text.PlainText }
                            Text { Layout.fillWidth:true; text:catalogCard.modelData.group; font.pixelSize:11; color:canvasPanel.editorColors.muted; elide:Text.ElideRight; textFormat:Text.PlainText }
                        }
                    }
                    background:Rectangle {
                        radius:7; clip:true
                        color:catalogCard.hovered?canvasPanel.editorColors.surface:canvasPanel.editorColors.panel
                        border.color:catalogCard.visualFocus || catalogCard.hovered?canvasPanel.editorColors.accent:canvasPanel.editorColors.border
                        Image {
                            visible:catalogCard.watermarkRelPath.length > 0
                            anchors { right:parent.right; verticalCenter:parent.verticalCenter; rightMargin:6 }
                            width:38; height:38
                            source:catalogCard.watermarkRelPath ? Qt.resolvedUrl(catalogCard.watermarkRelPath) : ""
                            sourceSize:Qt.size(48,48)
                            fillMode:Image.PreserveAspectFit; smooth:true
                            opacity:catalogCard.hovered ? 0.24 : 0.14
                            layer.enabled:true
                            layer.effect:MultiEffect {
                                colorization:1
                                colorizationColor:canvasPanel.editorColors.text
                                autoPaddingEnabled:false
                            }
                        }
                    }
                }
            }
        }
    }
}

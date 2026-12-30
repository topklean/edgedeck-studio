import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/MacroRegistry.js" as MacroReg
import "StudioPalette.js" as StudioPalette

// Interactive Node-Graph Canvas for the Macro Editor center pane:
// - Pan & zoom dot-grid canvas
// - Start trigger node -> draggable step cards with Input/Output ports
// - Cubic Bezier cables with live green execution highlight
// - Drag from any Output port to another card to re-chain execution order
Rectangle {
    id: canvasRoot
    objectName: "macroNodeCanvas"

    required property var colors
    property var i18n: null
    property var steps: []
    property var allCandidates: []
    property int selectedStepIndex: -1
    property bool isSwitchMode: false
    property bool editingStateB: false
    property bool activeMacroRunning: false
    property int runningMacroOrigIndex: -1
    property bool runningMacroStateB: false
    property var categoryForActionFn: null
    property var categoryColorFn: null
    property var categoryLabelFn: null
    property string activeLocale: ""

    signal selectStepRequested(int index)
    signal moveNodePositionRequested(int index, int x, int y)
    signal rechainRequested(int sourceIndex, int targetIndex)   // sourceIndex = -1 means Start node
    signal autoLayoutRequested(var positionsList)
    signal toggleStepEnabledRequested(int index, bool enabled)
    signal duplicateStepRequested(int index)
    signal removeStepRequested(int index)
    signal updateStepParamsRequested(int index, var paramsObj)
    signal openCatalogRequested()

    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property int nodeWidth: 232
    readonly property int nodeBaseHeight: 96
    readonly property int startNodeX: 28
    readonly property int startNodeY: 96
    readonly property int startNodeWidth: 132
    readonly property int startNodeHeight: 54

    property real panX: 16
    property real panY: 20
    property real canvasZoom: 1.0

    // Live drag overrides for smooth 60fps card moving without spamming disk writes
    property int draggingNodeIndex: -1
    property real dragNodeX: 0
    property real dragNodeY: 0

    // Interactive cable linking state (from Output port -> target card / Input port)
    property bool linkingActive: false
    property int linkSourceIndex: -2     // -1 = Start node, >= 0 = step index
    property real linkCursorWorldX: 0
    property real linkCursorWorldY: 0
    property int linkHoverTargetIndex: -1

    // Map of actual rendered heights per step index for accurate port alignment
    property var _nodeHeights: ({})

    radius: 9
    color: colors.bg
    border.width: 1
    border.color: colors.border
    clip: true

    function defaultNodePos(index) {
        const col = index % 3
        const row = Math.floor(index / 3)
        return {
            x: 212 + col * 288,
            y: 72 + row * 164
        }
    }

    function nodePos(index) {
        if (index === draggingNodeIndex) return { x: dragNodeX, y: dragNodeY }
        const s = (Array.isArray(steps) && index >= 0 && index < steps.length) ? steps[index] : null
        if (s && s.ui && typeof s.ui.x === "number" && typeof s.ui.y === "number")
            return { x: s.ui.x, y: s.ui.y }
        return defaultNodePos(index)
    }

    function nodeHeight(index) {
        const h = _nodeHeights[index]
        return (typeof h === "number" && h > 40) ? h : nodeBaseHeight
    }

    function setNodeHeight(index, h) {
        if (Math.abs((_nodeHeights[index] || 0) - h) < 2) return
        const next = Object.assign({}, _nodeHeights)
        next[index] = h
        _nodeHeights = next
        cablesCanvas.requestPaint()
    }

    function outputPortPos(index) {
        if (index === -1) {
            return { x: startNodeX + startNodeWidth, y: startNodeY + startNodeHeight * 0.5 }
        }
        const p = nodePos(index)
        return { x: p.x + nodeWidth, y: p.y + nodeHeight(index) * 0.5 }
    }

    function inputPortPos(index) {
        const p = nodePos(index)
        return { x: p.x, y: p.y + nodeHeight(index) * 0.5 }
    }

    function findTargetNodeAt(wx, wy, excludeIndex) {
        if (!Array.isArray(steps)) return -1
        for (let i = 0; i < steps.length; ++i) {
            if (i === excludeIndex) continue
            const p = nodePos(i)
            const h = nodeHeight(i)
            if (wx >= p.x - 18 && wx <= p.x + nodeWidth + 8 && wy >= p.y - 10 && wy <= p.y + h + 10)
                return i
        }
        return -1
    }

    function autoLayout() {
        if (!Array.isArray(steps) || steps.length === 0) return
        const positions = []
        for (let i = 0; i < steps.length; ++i) {
            positions.push(defaultNodePos(i))
        }
        autoLayoutRequested(positions)
        resetView()
    }

    function resetView() {
        panX = 16
        panY = 20
        canvasZoom = 1.0
        gridCanvas.requestPaint()
        cablesCanvas.requestPaint()
    }

    function setZoom(nextZoom) {
        canvasZoom = Math.max(0.55, Math.min(1.5, Math.round(nextZoom * 20) / 20))
        gridCanvas.requestPaint()
        cablesCanvas.requestPaint()
    }

    onStepsChanged: {
        _nodeHeights = ({})
        cablesCanvas.requestPaint()
    }
    onSelectedStepIndexChanged: cablesCanvas.requestPaint()
    onActiveMacroRunningChanged: cablesCanvas.requestPaint()
    onRunningMacroOrigIndexChanged: cablesCanvas.requestPaint()
    onPanXChanged: gridCanvas.requestPaint()
    onPanYChanged: gridCanvas.requestPaint()
    onCanvasZoomChanged: { gridCanvas.requestPaint(); cablesCanvas.requestPaint() }
    onDraggingNodeIndexChanged: cablesCanvas.requestPaint()
    onDragNodeXChanged: cablesCanvas.requestPaint()
    onDragNodeYChanged: cablesCanvas.requestPaint()
    onLinkingActiveChanged: cablesCanvas.requestPaint()
    onLinkCursorWorldXChanged: if (linkingActive) cablesCanvas.requestPaint()
    onLinkCursorWorldYChanged: if (linkingActive) cablesCanvas.requestPaint()
    onLinkHoverTargetIndexChanged: if (linkingActive) cablesCanvas.requestPaint()

    // Background dot grid
    Canvas {
        id: gridCanvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const step = Math.max(12, Math.round(24 * canvasRoot.canvasZoom))
            const ox = ((canvasRoot.panX % step) + step) % step
            const oy = ((canvasRoot.panY % step) + step) % step
            ctx.fillStyle = Qt.rgba(canvasRoot.colors.muted.r, canvasRoot.colors.muted.g, canvasRoot.colors.muted.b, 0.22)
            for (let x = ox; x < width; x += step) {
                for (let y = oy; y < height; y += step) {
                    ctx.fillRect(x, y, 2, 2)
                }
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    // Background pan & wheel zoom interaction
    MouseArea {
        id: panArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real startMouseX: 0
        property real startMouseY: 0
        property real startPanX: 0
        property real startPanY: 0
        onPressed: mouse => {
            startMouseX = mouse.x
            startMouseY = mouse.y
            startPanX = canvasRoot.panX
            startPanY = canvasRoot.panY
        }
        onPositionChanged: mouse => {
            if (!pressed) return
            canvasRoot.panX = startPanX + (mouse.x - startMouseX)
            canvasRoot.panY = startPanY + (mouse.y - startMouseY)
        }
        onClicked: {
            canvasRoot.selectStepRequested(-1)
        }
    }

    WheelHandler {
        target: null
        onWheel: event => {
            const delta = event.angleDelta.y > 0 ? 0.1 : -0.1
            canvasRoot.setZoom(canvasRoot.canvasZoom + delta)
        }
    }

    // Transformed world layer containing cables, Start node, and all step cards
    Item {
        id: worldLayer
        x: canvasRoot.panX
        y: canvasRoot.panY
        width: 4800
        height: 2800
        scale: canvasRoot.canvasZoom
        transformOrigin: Item.TopLeft

        // Cubic Bezier cables layer
        Canvas {
            id: cablesCanvas
            anchors.fill: parent
            z: 1

            function drawBezierLink(ctx, x1, y1, x2, y2, strokeColor, lineW, dashed, delayLabel) {
                const dx = Math.abs(x2 - x1)
                const ctrl = x2 >= x1 ? Math.max(48, dx * 0.45) : Math.max(90, dx * 0.35)
                const cx1 = x1 + ctrl
                const cy1 = y1
                const cx2 = x2 - ctrl
                const cy2 = y2

                ctx.save()
                ctx.beginPath()
                if (dashed && typeof ctx.setLineDash === "function") ctx.setLineDash([6, 5])
                ctx.strokeStyle = strokeColor
                ctx.lineWidth = lineW
                ctx.moveTo(x1, y1)
                ctx.bezierCurveTo(cx1, cy1, cx2, cy2, x2, y2)
                ctx.stroke()

                // Arrowhead at target input port
                if (typeof ctx.setLineDash === "function") ctx.setLineDash([])
                ctx.fillStyle = strokeColor
                ctx.beginPath()
                ctx.moveTo(x2, y2)
                ctx.lineTo(x2 - 9, y2 - 4.5)
                ctx.lineTo(x2 - 9, y2 + 4.5)
                ctx.closePath()
                ctx.fill()

                // Optional post-step delay badge at curve midpoint
                if (delayLabel) {
                    const mx = 0.125 * x1 + 0.375 * cx1 + 0.375 * cx2 + 0.125 * x2
                    const my = 0.125 * y1 + 0.375 * cy1 + 0.375 * cy2 + 0.125 * y2
                    ctx.font = "bold 10px sans-serif"
                    const tw = ctx.measureText(delayLabel).width + 12
                    const bh = 18
                    ctx.fillStyle = canvasRoot.colors.panel
                    ctx.strokeStyle = strokeColor
                    ctx.lineWidth = 1
                    ctx.beginPath()
                    ctx.roundedRect(mx - tw / 2, my - bh / 2, tw, bh, 9, 9)
                    ctx.fill()
                    ctx.stroke()
                    ctx.fillStyle = canvasRoot.colors.text
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.fillText(delayLabel, mx, my + 0.5)
                }
                ctx.restore()
            }

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const list = Array.isArray(canvasRoot.steps) ? canvasRoot.steps : []
                const isLiveBranch = canvasRoot.activeMacroRunning
                    && (!canvasRoot.isSwitchMode || canvasRoot.runningMacroStateB === canvasRoot.editingStateB)

                // Link from Start node -> first step
                if (list.length > 0) {
                    const pStart = canvasRoot.outputPortPos(-1)
                    const pFirst = canvasRoot.inputPortPos(0)
                    const firstLive = isLiveBranch && canvasRoot.runningMacroOrigIndex === 0
                    const col = firstLive ? "#22c55e" : canvasRoot.colors.accent
                    drawBezierLink(ctx, pStart.x, pStart.y, pFirst.x, pFirst.y, col, firstLive ? 3 : 2, false, "")
                }

                // Links between consecutive steps
                for (let i = 0; i < list.length - 1; ++i) {
                    const pA = canvasRoot.outputPortPos(i)
                    const pB = canvasRoot.inputPortPos(i + 1)
                    const stepA = list[i]
                    const stepB = list[i + 1]
                    const disabledLink = (stepA && stepA.enabled === false) || (stepB && stepB.enabled === false)
                    const liveLink = isLiveBranch && canvasRoot.runningMacroOrigIndex === (i + 1)
                    const selectedLink = canvasRoot.selectedStepIndex === i || canvasRoot.selectedStepIndex === (i + 1)
                    const col = liveLink ? "#22c55e"
                        : selectedLink ? canvasRoot.colors.accent
                        : disabledLink ? Qt.rgba(canvasRoot.colors.muted.r, canvasRoot.colors.muted.g, canvasRoot.colors.muted.b, 0.35)
                        : Qt.rgba(canvasRoot.colors.text.r, canvasRoot.colors.text.g, canvasRoot.colors.text.b, 0.45)
                    const delayBadge = (stepA && stepA.delayMs > 0) ? ("+" + MacroReg.formatDuration(stepA.delayMs)) : ""
                    drawBezierLink(ctx, pA.x, pA.y, pB.x, pB.y, col, liveLink ? 3 : (selectedLink ? 2.5 : 2), disabledLink, delayBadge)
                }

                // Active interactive drag cable
                if (canvasRoot.linkingActive && canvasRoot.linkSourceIndex >= -1) {
                    const src = canvasRoot.outputPortPos(canvasRoot.linkSourceIndex)
                    let tx = canvasRoot.linkCursorWorldX
                    let ty = canvasRoot.linkCursorWorldY
                    if (canvasRoot.linkHoverTargetIndex >= 0) {
                        const dst = canvasRoot.inputPortPos(canvasRoot.linkHoverTargetIndex)
                        tx = dst.x
                        ty = dst.y
                    }
                    const linkCol = canvasRoot.linkHoverTargetIndex >= 0 ? "#22c55e" : canvasRoot.colors.accent
                    drawBezierLink(ctx, src.x, src.y, tx, ty, linkCol, 2.5, true, "")
                }
            }
        }

        // Fixed Start / Trigger node
        Rectangle {
            id: startNode
            objectName: "macroStartNode"
            x: canvasRoot.startNodeX
            y: canvasRoot.startNodeY
            width: canvasRoot.startNodeWidth
            height: canvasRoot.startNodeHeight
            z: 2
            radius: 10
            color: canvasRoot.colors.panel
            border.width: 2
            border.color: canvasRoot.activeMacroRunning ? "#22c55e" : canvasRoot.colors.accent

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 14 }
                spacing: 8
                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: canvasRoot.activeMacroRunning ? "#22c55e" : canvasRoot.colors.accent
                    Text {
                        anchors.centerIn: parent
                        text: "▶"
                        color: "#ffffff"
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: canvasRoot.isSwitchMode
                        ? (canvasRoot.editingStateB
                            ? canvasRoot.tr("macroEditor.node.startB", null, "État B")
                            : canvasRoot.tr("macroEditor.node.startA", null, "État A"))
                        : canvasRoot.tr("macroEditor.node.start", null, "Départ")
                    color: canvasRoot.colors.text
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            // Start node Output Port (drag to any step to make it first)
            Rectangle {
                id: startOutPort
                width: 14; height: 14; radius: 7
                anchors.right: parent.right
                anchors.rightMargin: -7
                anchors.verticalCenter: parent.verticalCenter
                color: startOutMouse.containsMouse || (canvasRoot.linkingActive && canvasRoot.linkSourceIndex === -1)
                    ? "#22c55e" : canvasRoot.colors.accent
                border.width: 2
                border.color: canvasRoot.colors.panel

                MouseArea {
                    id: startOutMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.CrossCursor
                    onPressed: mouse => {
                        const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                        canvasRoot.linkingActive = true
                        canvasRoot.linkSourceIndex = -1
                        canvasRoot.linkCursorWorldX = pt.x
                        canvasRoot.linkCursorWorldY = pt.y
                        canvasRoot.linkHoverTargetIndex = -1
                    }
                    onPositionChanged: mouse => {
                        if (!canvasRoot.linkingActive) return
                        const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                        canvasRoot.linkCursorWorldX = pt.x
                        canvasRoot.linkCursorWorldY = pt.y
                        canvasRoot.linkHoverTargetIndex = canvasRoot.findTargetNodeAt(pt.x, pt.y, -1)
                    }
                    onReleased: {
                        if (canvasRoot.linkingActive && canvasRoot.linkHoverTargetIndex >= 0) {
                            canvasRoot.rechainRequested(-1, canvasRoot.linkHoverTargetIndex)
                        }
                        canvasRoot.linkingActive = false
                        canvasRoot.linkSourceIndex = -2
                        canvasRoot.linkHoverTargetIndex = -1
                    }
                    onCanceled: {
                        canvasRoot.linkingActive = false
                        canvasRoot.linkSourceIndex = -2
                        canvasRoot.linkHoverTargetIndex = -1
                    }
                }
            }
        }

        // Step Nodes
        Repeater {
            model: canvasRoot.steps
            delegate: Rectangle {
                id: nodeCard
                required property var modelData
                required property int index
                objectName: "macroNodeCard-" + index

                readonly property var computedPos: canvasRoot.nodePos(index)
                readonly property bool isDraggingThis: canvasRoot.draggingNodeIndex === index
                readonly property bool isSelected: canvasRoot.selectedStepIndex === index
                readonly property bool isEnabled: modelData.enabled !== false
                readonly property bool isLiveNode: canvasRoot.activeMacroRunning
                    && canvasRoot.runningMacroOrigIndex === index
                    && (!canvasRoot.isSwitchMode || canvasRoot.runningMacroStateB === canvasRoot.editingStateB)
                readonly property bool isLinkTarget: canvasRoot.linkingActive && canvasRoot.linkHoverTargetIndex === index
                readonly property string catId: typeof canvasRoot.categoryForActionFn === "function"
                    ? canvasRoot.categoryForActionFn(modelData.actionType) : "system"
                readonly property color catCol: typeof canvasRoot.categoryColorFn === "function"
                    ? canvasRoot.categoryColorFn(catId) : canvasRoot.colors.accent
                readonly property string catLbl: typeof canvasRoot.categoryLabelFn === "function"
                    ? canvasRoot.categoryLabelFn(catId) : catId

                x: isDraggingThis ? canvasRoot.dragNodeX : computedPos.x
                y: isDraggingThis ? canvasRoot.dragNodeY : computedPos.y
                width: canvasRoot.nodeWidth
                implicitHeight: Math.max(canvasRoot.nodeBaseHeight, nodeCol.implicitHeight + 10)
                height: implicitHeight
                z: isDraggingThis ? 20 : (isSelected ? 10 : 4)
                radius: 10
                opacity: isEnabled ? 1.0 : 0.5
                color: isLiveNode ? Qt.rgba(0.13, 0.77, 0.37, 0.14)
                    : isSelected ? canvasRoot.colors.selected : canvasRoot.colors.panel
                border.width: (isSelected || isLiveNode || isLinkTarget) ? 2 : 1
                border.color: (isLiveNode || isLinkTarget) ? "#22c55e"
                    : isSelected ? canvasRoot.colors.accent : canvasRoot.colors.border

                onHeightChanged: canvasRoot.setNodeHeight(index, height)
                Component.onCompleted: canvasRoot.setNodeHeight(index, height)

                ColumnLayout {
                    id: nodeCol
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    spacing: 0

                    // Colored header bar (also acts as node drag handle)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: 9
                        color: Qt.rgba(nodeCard.catCol.r, nodeCard.catCol.g, nodeCard.catCol.b, 0.22)

                        // Square off bottom corners of header strip
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 8
                            color: parent.color
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property real startWorldX: 0
                            property real startWorldY: 0
                            property real origNodeX: 0
                            property real origNodeY: 0
                            property bool moved: false
                            onPressed: mouse => {
                                const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                                startWorldX = pt.x
                                startWorldY = pt.y
                                origNodeX = nodeCard.computedPos.x
                                origNodeY = nodeCard.computedPos.y
                                moved = false
                                canvasRoot.selectStepRequested(nodeCard.index)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed) return
                                const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                                const dx = pt.x - startWorldX
                                const dy = pt.y - startWorldY
                                if (!moved && (Math.abs(dx) > 3 || Math.abs(dy) > 3)) {
                                    moved = true
                                    canvasRoot.draggingNodeIndex = nodeCard.index
                                }
                                if (moved) {
                                    canvasRoot.dragNodeX = Math.max(0, origNodeX + dx)
                                    canvasRoot.dragNodeY = Math.max(0, origNodeY + dy)
                                }
                            }
                            onReleased: {
                                if (moved) {
                                    const snappedX = Math.round(canvasRoot.dragNodeX / 16) * 16
                                    const snappedY = Math.round(canvasRoot.dragNodeY / 16) * 16
                                    canvasRoot.draggingNodeIndex = -1
                                    canvasRoot.moveNodePositionRequested(nodeCard.index, snappedX, snappedY)
                                }
                            }
                            onCanceled: {
                                canvasRoot.draggingNodeIndex = -1
                            }
                        }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 6 }
                            spacing: 6

                            Rectangle {
                                width: 18; height: 18; radius: 9
                                color: nodeCard.isLiveNode ? "#22c55e" : nodeCard.catCol
                                Text {
                                    anchors.centerIn: parent
                                    text: String(nodeCard.index + 1)
                                    color: "#ffffff"
                                    font.pixelSize: 10
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: nodeCard.catLbl
                                color: nodeCard.catCol
                                font.pixelSize: 11
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }

                            StudioButton {
                                implicitWidth: 20; implicitHeight: 20; font.pixelSize: 10
                                leftPadding: 0; rightPadding: 0
                                text: nodeCard.isEnabled ? "●" : "○"
                                onClicked: canvasRoot.toggleStepEnabledRequested(nodeCard.index, !nodeCard.isEnabled)
                            }
                            StudioButton {
                                implicitWidth: 20; implicitHeight: 20; font.pixelSize: 10
                                leftPadding: 0; rightPadding: 0
                                text: "⧉"
                                enabled: canvasRoot.steps.length < MacroReg.MAX_STEPS
                                onClicked: canvasRoot.duplicateStepRequested(nodeCard.index)
                            }
                            StudioButton {
                                implicitWidth: 20; implicitHeight: 20; font.pixelSize: 11
                                leftPadding: 0; rightPadding: 0
                                text: "×"
                                onClicked: canvasRoot.removeStepRequested(nodeCard.index)
                            }
                        }
                    }

                    // Card body
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: bodyCol.implicitHeight + 16

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: canvasRoot.selectStepRequested(nodeCard.index)
                        }

                        ColumnLayout {
                            id: bodyCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                            spacing: 5

                            Text {
                                Layout.fillWidth: true
                                text: {
                                    void canvasRoot.activeLocale
                                    return MacroReg.stepSummary(nodeCard.modelData, canvasRoot.allCandidates, canvasRoot.i18n)
                                }
                                color: canvasRoot.colors.text
                                font.pixelSize: 12
                                font.bold: true
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }

                            Text {
                                visible: !!(nodeCard.modelData.note || !nodeCard.isEnabled)
                                Layout.fillWidth: true
                                text: {
                                    const parts = []
                                    if (!nodeCard.isEnabled) parts.push(canvasRoot.tr("macroEditor.stepDisabledTag", null, "Désactivée"))
                                    if (nodeCard.modelData.note) parts.push(String(nodeCard.modelData.note))
                                    return parts.join(" · ")
                                }
                                color: canvasRoot.colors.muted
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }

                            // Quick delay presets directly on Pause nodes
                            RowLayout {
                                visible: nodeCard.modelData.actionType === "macro_delay"
                                Layout.fillWidth: true
                                spacing: 3
                                Repeater {
                                    model: MacroReg.DELAY_PRESETS
                                    delegate: StudioButton {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: 20; font.pixelSize: 10
                                        leftPadding: 2; rightPadding: 2
                                        highlighted: nodeCard.modelData.params && Number(nodeCard.modelData.params.ms) === modelData.ms
                                        text: modelData.label
                                        onClicked: {
                                            const p = Object.assign({}, nodeCard.modelData.params || ({}), { ms: modelData.ms })
                                            canvasRoot.updateStepParamsRequested(nodeCard.index, p)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Input Port (left center)
                Rectangle {
                    width: 14; height: 14; radius: 7
                    anchors.left: parent.left
                    anchors.leftMargin: -7
                    anchors.verticalCenter: parent.verticalCenter
                    color: nodeCard.isLinkTarget ? "#22c55e" : canvasRoot.colors.surface
                    border.width: 2
                    border.color: nodeCard.isLinkTarget ? "#22c55e" : nodeCard.catCol
                }

                // Output Port (right center) — drag to another node to chain directly after this one
                Rectangle {
                    id: outPort
                    width: 14; height: 14; radius: 7
                    anchors.right: parent.right
                    anchors.rightMargin: -7
                    anchors.verticalCenter: parent.verticalCenter
                    color: outPortMouse.containsMouse || (canvasRoot.linkingActive && canvasRoot.linkSourceIndex === nodeCard.index)
                        ? "#22c55e" : nodeCard.catCol
                    border.width: 2
                    border.color: canvasRoot.colors.panel

                    MouseArea {
                        id: outPortMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.CrossCursor
                        onPressed: mouse => {
                            const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                            canvasRoot.linkingActive = true
                            canvasRoot.linkSourceIndex = nodeCard.index
                            canvasRoot.linkCursorWorldX = pt.x
                            canvasRoot.linkCursorWorldY = pt.y
                            canvasRoot.linkHoverTargetIndex = -1
                        }
                        onPositionChanged: mouse => {
                            if (!canvasRoot.linkingActive) return
                            const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                            canvasRoot.linkCursorWorldX = pt.x
                            canvasRoot.linkCursorWorldY = pt.y
                            canvasRoot.linkHoverTargetIndex = canvasRoot.findTargetNodeAt(pt.x, pt.y, nodeCard.index)
                        }
                        onReleased: {
                            if (canvasRoot.linkingActive && canvasRoot.linkHoverTargetIndex >= 0) {
                                canvasRoot.rechainRequested(nodeCard.index, canvasRoot.linkHoverTargetIndex)
                            }
                            canvasRoot.linkingActive = false
                            canvasRoot.linkSourceIndex = -2
                            canvasRoot.linkHoverTargetIndex = -1
                        }
                        onCanceled: {
                            canvasRoot.linkingActive = false
                            canvasRoot.linkSourceIndex = -2
                            canvasRoot.linkHoverTargetIndex = -1
                        }
                    }
                }
            }
        }
    }

    // Empty hint overlay when no steps yet
    Rectangle {
        visible: !Array.isArray(canvasRoot.steps) || canvasRoot.steps.length === 0
        anchors.centerIn: parent
        implicitWidth: Math.min(320, parent.width - 40)
        implicitHeight: emptyHintCol.implicitHeight + 24
        radius: 10
        color: Qt.rgba(canvasRoot.colors.panel.r, canvasRoot.colors.panel.g, canvasRoot.colors.panel.b, 0.92)
        border.width: 1
        border.color: canvasRoot.colors.border
        ColumnLayout {
            id: emptyHintCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
            spacing: 8
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: canvasRoot.tr("macroEditor.node.emptyHint", null, "Ajoute une action depuis le catalogue à droite ou ci-dessous, puis relie les cartes entre elles en glissant depuis leurs ports.")
                color: canvasRoot.colors.muted
                font.pixelSize: 12
                textFormat: Text.PlainText
            }
            StudioButton {
                Layout.alignment: Qt.AlignHCenter
                implicitHeight: 30; font.pixelSize: 12
                highlighted: true
                text: "+ " + canvasRoot.tr("macroEditor.addActionCatalog", null, "Ajouter une action")
                onClicked: canvasRoot.openCatalogRequested()
            }
        }
    }

    // Floating canvas toolbar (top-right): Zoom, Auto-Align, Reset view
    Rectangle {
        anchors { top: parent.top; right: parent.right; margins: 10 }
        implicitHeight: 32
        implicitWidth: toolbarRow.implicitWidth + 10
        radius: 8
        color: Qt.rgba(canvasRoot.colors.panel.r, canvasRoot.colors.panel.g, canvasRoot.colors.panel.b, 0.92)
        border.width: 1
        border.color: canvasRoot.colors.border
        z: 30

        RowLayout {
            id: toolbarRow
            anchors.centerIn: parent
            spacing: 4

            StudioButton {
                implicitWidth: 26; implicitHeight: 24; font.pixelSize: 12
                leftPadding: 0; rightPadding: 0
                text: "−"
                onClicked: canvasRoot.setZoom(canvasRoot.canvasZoom - 0.1)
            }
            Text {
                text: Math.round(canvasRoot.canvasZoom * 100) + " %"
                color: canvasRoot.colors.text
                font.pixelSize: 11
                font.bold: true
                textFormat: Text.PlainText
            }
            StudioButton {
                implicitWidth: 26; implicitHeight: 24; font.pixelSize: 12
                leftPadding: 0; rightPadding: 0
                text: "+"
                onClicked: canvasRoot.setZoom(canvasRoot.canvasZoom + 0.1)
            }
            Rectangle { width: 1; height: 16; color: canvasRoot.colors.border }
            StudioButton {
                objectName: "macroNodeAutoLayoutBtn"
                implicitHeight: 24; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.autoLayout", null, "Aligner")
                enabled: Array.isArray(canvasRoot.steps) && canvasRoot.steps.length > 0
                onClicked: canvasRoot.autoLayout()
            }
            StudioButton {
                implicitHeight: 24; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.resetView", null, "Centrer")
                onClicked: canvasRoot.resetView()
            }
        }
    }

    // Subtle bottom-left helper tip
    Rectangle {
        visible: Array.isArray(canvasRoot.steps) && canvasRoot.steps.length > 0
        anchors { left: parent.left; bottom: parent.bottom; margins: 10 }
        implicitHeight: 24
        implicitWidth: tipText.implicitWidth + 14
        radius: 6
        color: Qt.rgba(canvasRoot.colors.panel.r, canvasRoot.colors.panel.g, canvasRoot.colors.panel.b, 0.86)
        border.width: 1
        border.color: canvasRoot.colors.border
        z: 30
        Text {
            id: tipText
            anchors.centerIn: parent
            text: canvasRoot.tr("macroEditor.node.dragTip", null, "Glisse l'en-tête pour déplacer · Tire d'un port ● vers une carte pour ré-enchaîner")
            color: canvasRoot.colors.muted
            font.pixelSize: 10
            textFormat: Text.PlainText
        }
    }
}

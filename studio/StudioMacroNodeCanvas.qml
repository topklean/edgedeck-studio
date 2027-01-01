import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/MacroRegistry.js" as MacroReg
import "StudioPalette.js" as StudioPalette

// High-performance Node-Graph Canvas for the Macro Editor (Lot A):
// - GPU tiled dot grid (0ms CPU on pan/zoom)
// - Single viewport-sized Canvas for all Bezier cables + live preview (<1ms/frame, 0 ghost arrows)
// - Click anywhere on a card to select; drag ONLY via title bar (single or multi-selection)
// - Left-drag on background = box multi-select; Middle/Right/Space+Left drag = Pan
// - Cursor-centered wheel zoom + Frame All (F) + Delete/Duplicate/Select-All/Link (L) shortcuts
// - Click cable (or port right-click) to select & delete links without deleting cards
Rectangle {
    id: canvasRoot
    objectName: "macroNodeCanvas"
    focus: true

    required property var colors
    property var i18n: null
    property var graph: ({ nodes: [], edges: [] })
    property var allCandidates: []
    property var selectedNodeIds: []
    property string selectedEdgeId: ""
    property bool canPaste: false
    property bool showMinimap: true
    property bool isSwitchMode: false
    property bool editingStateB: false
    property bool activeMacroRunning: false
    property string runningNodeId: ""
    property bool runningMacroStateB: false
    property var categoryForActionFn: null
    property var categoryColorFn: null
    property var categoryLabelFn: null
    property string activeLocale: ""

    signal selectionChangedRequested(var nodeIds, string edgeId)
    signal moveNodesRequested(var positionsMap)
    signal connectEdgeRequested(string fromId, string toId)
    signal connectSelectedNodesRequested(var nodeIds)
    signal disconnectEdgeRequested(string edgeId)
    signal removeNodesRequested(var nodeIds)
    signal duplicateNodesRequested(var nodeIds)
    signal copyNodesRequested(var nodeIds)
    signal pasteNodesRequested(real worldX, real worldY)
    signal addNodeAtRequested(string actionType, var paramsObj, real worldX, real worldY)
    signal createFrameRequested(var nodeIds, real worldX, real worldY)
    signal updateFrameRequested(string frameId, var patchObj)
    signal removeFrameRequested(string frameId)
    signal toggleNodesEnabledRequested(var nodeIds, bool enabled)
    signal updateNodeParamsRequested(string nodeId, var paramsObj)
    signal autoLayoutRequested()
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

    readonly property var nodesList: (graph && Array.isArray(graph.nodes)) ? graph.nodes : []
    readonly property var edgesList: (graph && Array.isArray(graph.edges)) ? graph.edges : []
    readonly property var framesList: (graph && Array.isArray(graph.frames)) ? graph.frames : []
    readonly property var nodeById: {
        const map = Object.create(null)
        for (let i = 0; i < nodesList.length; ++i) {
            if (nodesList[i] && nodesList[i].id) map[nodesList[i].id] = nodesList[i]
        }
        return map
    }
    readonly property var connectedOrder: MacroReg.connectedNodeOrder(graph)
    readonly property bool isLiveBranch: activeMacroRunning && (!isSwitchMode || runningMacroStateB === editingStateB)

    readonly property int nodeWidth: 232
    readonly property int nodeBaseHeight: 92
    readonly property int startNodeX: 28
    readonly property int startNodeY: 96
    readonly property int startNodeWidth: 132
    readonly property int startNodeHeight: 54

    property real panX: 16
    property real panY: 20
    property real canvasZoom: 1.0
    property bool spacePressed: false

    // Smooth GPU live drag delta for single or multi-selected nodes (and frame dragging)
    property var liveDragMap: ({})     // { [nodeId]: true }
    property real liveDragDeltaX: 0
    property real liveDragDeltaY: 0
    property bool isDraggingNodes: false
    property string draggingFrameId: ""
    property real draggingFrameDX: 0
    property real draggingFrameDY: 0
    property string resizingFrameId: ""
    property real resizingFrameDW: 0
    property real resizingFrameDH: 0
    property string editingFrameTitleId: ""

    // Context menu world coordinates
    property real ctxWorldX: 240
    property real ctxWorldY: 120

    // Interactive cable linking state
    property bool linkingActive: false
    property string linkSourceId: ""
    property real linkCursorWorldX: 0
    property real linkCursorWorldY: 0
    property string linkHoverTargetId: ""
    property bool linkWouldCycle: false

    // Marquee / box-selection state (in viewport coordinates)
    property bool boxSelecting: false
    property real boxStartX: 0
    property real boxStartY: 0
    property real boxCurX: 0
    property real boxCurY: 0

    // Actual rendered heights per nodeId for exact vertical port centering
    property var _nodeHeights: ({})

    function repaintCables() {
        if (cablesViewportCanvas) cablesViewportCanvas.requestPaint()
        if (minimapCanvas && showMinimap) minimapCanvas.requestPaint()
    }

    onGraphChanged: repaintCables()
    onSelectedNodeIdsChanged: repaintCables()
    onSelectedEdgeIdChanged: repaintCables()
    onPanXChanged: repaintCables()
    onPanYChanged: repaintCables()
    onCanvasZoomChanged: repaintCables()
    onIsDraggingNodesChanged: repaintCables()
    onLiveDragDeltaXChanged: if (isDraggingNodes) repaintCables()
    onLiveDragDeltaYChanged: if (isDraggingNodes) repaintCables()
    onLinkingActiveChanged: repaintCables()
    onLinkSourceIdChanged: repaintCables()
    onLinkCursorWorldXChanged: if (linkingActive) repaintCables()
    onLinkCursorWorldYChanged: if (linkingActive) repaintCables()
    onLinkHoverTargetIdChanged: if (linkingActive) repaintCables()
    onLinkWouldCycleChanged: if (linkingActive) repaintCables()
    onActiveMacroRunningChanged: repaintCables()
    onRunningNodeIdChanged: repaintCables()
    on_NodeHeightsChanged: repaintCables()

    radius: 9
    color: colors.bg
    border.width: 1
    border.color: colors.border
    clip: true

    function isNodeSelected(nid) {
        return Array.isArray(selectedNodeIds) && selectedNodeIds.indexOf(nid) >= 0
    }

    function nodeVisualX(nid) {
        if (nid === "start") return startNodeX
        const n = nodeById[nid]
        const base = (n && n.ui && typeof n.ui.x === "number") ? n.ui.x : 224
        return (isDraggingNodes && liveDragMap[nid]) ? Math.max(0, base + liveDragDeltaX) : base
    }

    function nodeVisualY(nid) {
        if (nid === "start") return startNodeY
        const n = nodeById[nid]
        const base = (n && n.ui && typeof n.ui.y === "number") ? n.ui.y : 72
        return (isDraggingNodes && liveDragMap[nid]) ? Math.max(0, base + liveDragDeltaY) : base
    }

    function nodeHeight(nid) {
        if (nid === "start") return startNodeHeight
        const h = _nodeHeights[nid]
        return (typeof h === "number" && h > 40) ? h : nodeBaseHeight
    }

    function setNodeHeight(nid, h) {
        if (!nid || Math.abs((_nodeHeights[nid] || 0) - h) < 2) return
        const next = Object.assign({}, _nodeHeights)
        next[nid] = h
        _nodeHeights = next
    }

    function outPortX(nid) {
        return nid === "start" ? (startNodeX + startNodeWidth) : (nodeVisualX(nid) + nodeWidth)
    }

    function outPortY(nid) {
        return nid === "start" ? (startNodeY + startNodeHeight * 0.5) : (nodeVisualY(nid) + nodeHeight(nid) * 0.5)
    }

    function inPortX(nid) {
        return nodeVisualX(nid)
    }

    function inPortY(nid) {
        return nodeVisualY(nid) + nodeHeight(nid) * 0.5
    }

    function findTargetNodeAt(wx, wy, excludeId) {
        for (let i = nodesList.length - 1; i >= 0; --i) {
            const n = nodesList[i]
            if (!n || n.id === excludeId) continue
            const nx = nodeVisualX(n.id)
            const ny = nodeVisualY(n.id)
            const nh = nodeHeight(n.id)
            if (wx >= nx - 18 && wx <= nx + nodeWidth + 8 && wy >= ny - 10 && wy <= ny + nh + 10)
                return n.id
        }
        return ""
    }

    function findEdgeAtWorldPoint(wx, wy) {
        const thresholdSq = 12 * 12
        for (let i = edgesList.length - 1; i >= 0; --i) {
            const e = edgesList[i]
            if (!e) continue
            const x1 = outPortX(e.from)
            const y1 = outPortY(e.from)
            const x2 = inPortX(e.to)
            const y2 = inPortY(e.to)
            const dx = Math.abs(x2 - x1)
            const ctrl = x2 >= x1 ? Math.max(48, dx * 0.45) : Math.max(96, dx * 0.35)
            const cx1 = x1 + ctrl, cy1 = y1, cx2 = x2 - ctrl, cy2 = y2
            for (let s = 0; s <= 16; ++s) {
                const t = s / 16
                const mt = 1 - t
                const bx = mt * mt * mt * x1 + 3 * mt * mt * t * cx1 + 3 * mt * t * t * cx2 + t * t * t * x2
                const by = mt * mt * mt * y1 + 3 * mt * mt * t * cy1 + 3 * mt * t * t * cy2 + t * t * t * y2
                const ddx = wx - bx
                const ddy = wy - by
                if (ddx * ddx + ddy * ddy <= thresholdSq) return e.id
            }
        }
        return ""
    }

    function selectSingleNode(nid, additive) {
        canvasRoot.forceActiveFocus()
        if (additive) {
            const cur = Array.isArray(selectedNodeIds) ? selectedNodeIds.slice() : []
            const idx = cur.indexOf(nid)
            if (idx >= 0) cur.splice(idx, 1)
            else cur.push(nid)
            selectionChangedRequested(cur, "")
        } else {
            selectionChangedRequested(nid ? [nid] : [], "")
        }
    }

    function setZoomAt(nextZoom, pivotViewX, pivotViewY) {
        const clamped = Math.max(0.45, Math.min(1.6, Math.round(nextZoom * 20) / 20))
        if (Math.abs(clamped - canvasZoom) < 0.001) return
        const px = pivotViewX !== undefined ? pivotViewX : (width * 0.5)
        const py = pivotViewY !== undefined ? pivotViewY : (height * 0.5)
        const worldX = (px - panX) / canvasZoom
        const worldY = (py - panY) / canvasZoom
        canvasZoom = clamped
        panX = px - worldX * canvasZoom
        panY = py - worldY * canvasZoom
    }

    function frameAll() {
        let minX = startNodeX
        let minY = startNodeY
        let maxX = startNodeX + startNodeWidth
        let maxY = startNodeY + startNodeHeight
        for (let i = 0; i < nodesList.length; ++i) {
            const n = nodesList[i]
            const nx = nodeVisualX(n.id)
            const ny = nodeVisualY(n.id)
            const nh = nodeHeight(n.id)
            if (nx < minX) minX = nx
            if (ny < minY) minY = ny
            if (nx + nodeWidth > maxX) maxX = nx + nodeWidth
            if (ny + nh > maxY) maxY = ny + nh
        }
        const pad = 48
        const spanW = Math.max(200, (maxX - minX) + pad * 2)
        const spanH = Math.max(160, (maxY - minY) + pad * 2)
        const fitZoom = Math.max(0.5, Math.min(1.15, Math.min(width / spanW, height / spanH)))
        canvasZoom = Math.round(fitZoom * 20) / 20
        panX = (width - (maxX - minX) * canvasZoom) * 0.5 - minX * canvasZoom
        panY = (height - (maxY - minY) * canvasZoom) * 0.5 - minY * canvasZoom
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
            spacePressed = true
            event.accepted = true
        } else if (event.key === Qt.Key_Escape) {
            if (linkingActive) {
                linkingActive = false
                linkSourceId = ""
                linkHoverTargetId = ""
                linkWouldCycle = false
            } else {
                selectionChangedRequested([], "")
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
            if (selectedEdgeId) {
                disconnectEdgeRequested(selectedEdgeId)
                event.accepted = true
            } else if (Array.isArray(selectedNodeIds) && selectedNodeIds.length > 0) {
                removeNodesRequested(selectedNodeIds.slice())
                event.accepted = true
            }
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_A) {
            selectionChangedRequested(nodesList.map(n => n.id), "")
            event.accepted = true
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_D) {
            if (Array.isArray(selectedNodeIds) && selectedNodeIds.length > 0) {
                duplicateNodesRequested(selectedNodeIds.slice())
                event.accepted = true
            }
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
            if (Array.isArray(selectedNodeIds) && selectedNodeIds.length > 0) {
                copyNodesRequested(selectedNodeIds.slice())
                event.accepted = true
            }
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
            if (canPaste) {
                pasteNodesRequested(NaN, NaN)
                event.accepted = true
            }
        } else if (event.key === Qt.Key_F && !(event.modifiers & Qt.ControlModifier)) {
            frameAll()
            event.accepted = true
        } else if (event.key === Qt.Key_L && !(event.modifiers & Qt.AltModifier)) {
            if (Array.isArray(selectedNodeIds) && selectedNodeIds.length >= 2) {
                connectSelectedNodesRequested(selectedNodeIds.slice())
                event.accepted = true
            }
        }
    }

    Keys.onReleased: event => {
        if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
            spacePressed = false
            event.accepted = true
        }
    }

    // GPU tiled dot grid (zero CPU repaint during pan/zoom)
    Image {
        id: tiledGrid
        readonly property int tileStep: Math.max(12, Math.round(24 * canvasRoot.canvasZoom))
        x: ((canvasRoot.panX % tileStep) + tileStep) % tileStep - tileStep
        y: ((canvasRoot.panY % tileStep) + tileStep) % tileStep - tileStep
        width: parent.width + tileStep * 2
        height: parent.height + tileStep * 2
        fillMode: Image.Tile
        sourceSize: Qt.size(tileStep, tileStep)
        opacity: 0.24
        source: "data:image/svg+xml;utf8," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><circle cx='2' cy='2' r='1.35' fill='"
            + String(canvasRoot.colors.muted) + "'/></svg>"
        )
    }

    // Background interaction:
    // - Left-drag = Box multi-select (or Pan when Space is held)
    // - Middle-drag / Right-drag = Pan
    // - Left-click = Hit-test cable or clear selection
    MouseArea {
        id: bgMouseArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: (panning || canvasRoot.spacePressed)
            ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
            : Qt.ArrowCursor

        property bool panning: false
        property bool moved: false
        property real startX: 0
        property real startY: 0
        property real startPanX: 0
        property real startPanY: 0

        onPressed: mouse => {
            canvasRoot.forceActiveFocus()
            startX = mouse.x
            startY = mouse.y
            startPanX = canvasRoot.panX
            startPanY = canvasRoot.panY
            moved = false
            if (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton || canvasRoot.spacePressed) {
                panning = true
                canvasRoot.boxSelecting = false
            } else {
                panning = false
                canvasRoot.boxStartX = mouse.x
                canvasRoot.boxStartY = mouse.y
                canvasRoot.boxCurX = mouse.x
                canvasRoot.boxCurY = mouse.y
            }
        }

        onPositionChanged: mouse => {
            if (!pressed) return
            const dx = mouse.x - startX
            const dy = mouse.y - startY
            if (!moved && (Math.abs(dx) > 4 || Math.abs(dy) > 4)) moved = true
            if (!moved) return
            if (panning) {
                canvasRoot.panX = startPanX + dx
                canvasRoot.panY = startPanY + dy
            } else {
                canvasRoot.boxSelecting = true
                canvasRoot.boxCurX = mouse.x
                canvasRoot.boxCurY = mouse.y
                const bx1 = (Math.min(canvasRoot.boxStartX, canvasRoot.boxCurX) - canvasRoot.panX) / canvasRoot.canvasZoom
                const by1 = (Math.min(canvasRoot.boxStartY, canvasRoot.boxCurY) - canvasRoot.panY) / canvasRoot.canvasZoom
                const bx2 = (Math.max(canvasRoot.boxStartX, canvasRoot.boxCurX) - canvasRoot.panX) / canvasRoot.canvasZoom
                const by2 = (Math.max(canvasRoot.boxStartY, canvasRoot.boxCurY) - canvasRoot.panY) / canvasRoot.canvasZoom
                const hitObjs = []
                for (let i = 0; i < canvasRoot.nodesList.length; ++i) {
                    const n = canvasRoot.nodesList[i]
                    const nx = canvasRoot.nodeVisualX(n.id)
                    const ny = canvasRoot.nodeVisualY(n.id)
                    const nh = canvasRoot.nodeHeight(n.id)
                    if (nx + canvasRoot.nodeWidth >= bx1 && nx <= bx2 && ny + nh >= by1 && ny <= by2)
                        hitObjs.push({ id: n.id, x: nx, y: ny })
                }
                hitObjs.sort((a, b) => (a.x !== b.x) ? (a.x - b.x) : (a.y - b.y))
                canvasRoot.selectionChangedRequested(hitObjs.map(h => h.id), "")
            }
        }

        onReleased: mouse => {
            if (!moved && mouse.button === Qt.LeftButton) {
                const wx = (mouse.x - canvasRoot.panX) / canvasRoot.canvasZoom
                const wy = (mouse.y - canvasRoot.panY) / canvasRoot.canvasZoom
                const hitEdge = canvasRoot.findEdgeAtWorldPoint(wx, wy)
                if (hitEdge) canvasRoot.selectionChangedRequested([], hitEdge)
                else canvasRoot.selectionChangedRequested([], "")
            } else if (!moved && mouse.button === Qt.RightButton) {
                canvasRoot.ctxWorldX = Math.max(0, (mouse.x - canvasRoot.panX) / canvasRoot.canvasZoom)
                canvasRoot.ctxWorldY = Math.max(0, (mouse.y - canvasRoot.panY) / canvasRoot.canvasZoom)
                contextMenuPopup.x = Math.min(canvasRoot.width - contextMenuPopup.width - 8, Math.max(8, mouse.x))
                contextMenuPopup.y = Math.min(canvasRoot.height - contextMenuPopup.height - 8, Math.max(8, mouse.y))
                contextMenuPopup.open()
            }
            panning = false
            canvasRoot.boxSelecting = false
        }

        onCanceled: {
            panning = false
            canvasRoot.boxSelecting = false
        }
    }

    // Cursor-centered wheel zoom
    WheelHandler {
        target: null
        onWheel: event => {
            const delta = event.angleDelta.y > 0 ? 0.1 : -0.1
            canvasRoot.setZoomAt(canvasRoot.canvasZoom + delta, event.x, event.y)
        }
    }

    // Visual Comment / Grouping Frames layer (behind cables & cards, z: 2)
    Item {
        id: framesLayer
        x: canvasRoot.panX
        y: canvasRoot.panY
        width: 1
        height: 1
        z: 2
        scale: canvasRoot.canvasZoom
        transformOrigin: Item.TopLeft

        Repeater {
            model: canvasRoot.framesList
            delegate: Rectangle {
                id: frameRect
                required property var modelData
                objectName: "macroNodeFrame-" + modelData.id
                readonly property string fid: modelData.id
                readonly property color fCol: modelData.color || "#6366f1"
                readonly property bool isDraggingThis: canvasRoot.draggingFrameId === fid
                readonly property bool isResizingThis: canvasRoot.resizingFrameId === fid

                x: modelData.x + (isDraggingThis ? canvasRoot.draggingFrameDX : 0)
                y: modelData.y + (isDraggingThis ? canvasRoot.draggingFrameDY : 0)
                width: Math.max(200, modelData.width + (isResizingThis ? canvasRoot.resizingFrameDW : 0))
                height: Math.max(140, modelData.height + (isResizingThis ? canvasRoot.resizingFrameDH : 0))
                radius: 10
                color: Qt.rgba(fCol.r, fCol.g, fCol.b, 0.08)
                border.width: 1.5
                border.color: Qt.rgba(fCol.r, fCol.g, fCol.b, 0.45)

                // Frame header bar (drag moves frame + all cards inside!)
                Rectangle {
                    id: frameHeader
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: 30
                    radius: 9
                    color: Qt.rgba(frameRect.fCol.r, frameRect.fCol.g, frameRect.fCol.b, 0.22)
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 8
                        color: parent.color
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real startWX: 0
                        property real startWY: 0
                        property bool moved: false
                        property var containedIds: []

                        onDoubleClicked: {
                            canvasRoot.editingFrameTitleId = frameRect.fid
                        }
                        onPressed: mouse => {
                            canvasRoot.forceActiveFocus()
                            const pt = mapToItem(framesLayer, mouse.x, mouse.y)
                            startWX = pt.x
                            startWY = pt.y
                            moved = false
                            // Collect nodes whose center lies inside this frame
                            const inside = []
                            const fx1 = frameRect.modelData.x
                            const fy1 = frameRect.modelData.y
                            const fx2 = fx1 + frameRect.modelData.width
                            const fy2 = fy1 + frameRect.modelData.height
                            for (let i = 0; i < canvasRoot.nodesList.length; ++i) {
                                const n = canvasRoot.nodesList[i]
                                const cx = canvasRoot.nodeVisualX(n.id) + canvasRoot.nodeWidth * 0.5
                                const cy = canvasRoot.nodeVisualY(n.id) + canvasRoot.nodeHeight(n.id) * 0.5
                                if (cx >= fx1 && cx <= fx2 && cy >= fy1 && cy <= fy2) inside.push(n.id)
                            }
                            containedIds = inside
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return
                            const pt = mapToItem(framesLayer, mouse.x, mouse.y)
                            const dx = pt.x - startWX
                            const dy = pt.y - startWY
                            if (!moved && (Math.abs(dx) > 3 || Math.abs(dy) > 3)) {
                                moved = true
                                canvasRoot.draggingFrameId = frameRect.fid
                                if (containedIds.length > 0) {
                                    const dmap = Object.create(null)
                                    for (let i = 0; i < containedIds.length; ++i) dmap[containedIds[i]] = true
                                    canvasRoot.liveDragMap = dmap
                                    canvasRoot.isDraggingNodes = true
                                }
                            }
                            if (moved) {
                                canvasRoot.draggingFrameDX = dx
                                canvasRoot.draggingFrameDY = dy
                                if (containedIds.length > 0) {
                                    canvasRoot.liveDragDeltaX = dx
                                    canvasRoot.liveDragDeltaY = dy
                                }
                            }
                        }
                        onReleased: {
                            if (moved) {
                                const nx = Math.max(0, Math.round((frameRect.modelData.x + canvasRoot.draggingFrameDX) / 16) * 16)
                                const ny = Math.max(0, Math.round((frameRect.modelData.y + canvasRoot.draggingFrameDY) / 16) * 16)
                                const posMap = Object.create(null)
                                for (let i = 0; i < containedIds.length; ++i) {
                                    const id = containedIds[i]
                                    const n = canvasRoot.nodeById[id]
                                    const bx = (n && n.ui) ? n.ui.x : 224
                                    const by = (n && n.ui) ? n.ui.y : 72
                                    posMap[id] = {
                                        x: Math.max(0, Math.round((bx + canvasRoot.draggingFrameDX) / 16) * 16),
                                        y: Math.max(0, Math.round((by + canvasRoot.draggingFrameDY) / 16) * 16)
                                    }
                                }
                                canvasRoot.draggingFrameId = ""
                                canvasRoot.draggingFrameDX = 0
                                canvasRoot.draggingFrameDY = 0
                                canvasRoot.isDraggingNodes = false
                                canvasRoot.liveDragMap = ({})
                                canvasRoot.liveDragDeltaX = 0
                                canvasRoot.liveDragDeltaY = 0
                                canvasRoot.updateFrameRequested(frameRect.fid, { x: nx, y: ny })
                                if (containedIds.length > 0) canvasRoot.moveNodesRequested(posMap)
                            }
                            containedIds = []
                        }
                        onCanceled: {
                            canvasRoot.draggingFrameId = ""
                            canvasRoot.draggingFrameDX = 0
                            canvasRoot.draggingFrameDY = 0
                            canvasRoot.isDraggingNodes = false
                            canvasRoot.liveDragMap = ({})
                            canvasRoot.liveDragDeltaX = 0
                            canvasRoot.liveDragDeltaY = 0
                            containedIds = []
                        }
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 6 }
                        spacing: 6

                        // Visual color picker dot
                        Rectangle {
                            width: 12; height: 12; radius: 6
                            color: frameRect.fCol
                            border.width: 1; border.color: "#ffffff"
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -3
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    macroFrameColorPicker.openForFrame(frameRect.fid, frameRect.modelData.color || "#6366f1")
                                }
                            }
                        }

                        Text {
                            visible: canvasRoot.editingFrameTitleId !== frameRect.fid
                            Layout.fillWidth: true
                            text: frameRect.modelData.title
                            color: canvasRoot.colors.text
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        TextField {
                            visible: canvasRoot.editingFrameTitleId === frameRect.fid
                            Layout.fillWidth: true
                            implicitHeight: 22; font.pixelSize: 11
                            color: canvasRoot.colors.text
                            text: frameRect.modelData.title
                            background: StudioControlBackground { owner: parent; ink: canvasRoot.colors; down: false; focused: parent.activeFocus; radius: 4 }
                            onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                            onEditingFinished: {
                                const t = text.trim()
                                if (t && t !== frameRect.modelData.title)
                                    canvasRoot.updateFrameRequested(frameRect.fid, { title: t })
                                canvasRoot.editingFrameTitleId = ""
                            }
                        }

                        StudioButton {
                            implicitWidth: 20; implicitHeight: 20; font.pixelSize: 11
                            leftPadding: 0; rightPadding: 0
                            text: "×"
                            onClicked: canvasRoot.removeFrameRequested(frameRect.fid)
                        }
                    }
                }

                // Bottom-right resize handle
                Rectangle {
                    width: 14; height: 14; radius: 3
                    anchors { right: parent.right; bottom: parent.bottom; margins: 2 }
                    color: resizeMouse.containsMouse ? frameRect.fCol : Qt.rgba(frameRect.fCol.r, frameRect.fCol.g, frameRect.fCol.b, 0.4)
                    MouseArea {
                        id: resizeMouse
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.SizeFDiagCursor
                        property real startWX: 0
                        property real startWY: 0
                        onPressed: mouse => {
                            const pt = mapToItem(framesLayer, mouse.x, mouse.y)
                            startWX = pt.x
                            startWY = pt.y
                            canvasRoot.resizingFrameId = frameRect.fid
                            canvasRoot.resizingFrameDW = 0
                            canvasRoot.resizingFrameDH = 0
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return
                            const pt = mapToItem(framesLayer, mouse.x, mouse.y)
                            canvasRoot.resizingFrameDW = pt.x - startWX
                            canvasRoot.resizingFrameDH = pt.y - startWY
                        }
                        onReleased: {
                            const nw = Math.max(200, Math.round((frameRect.modelData.width + canvasRoot.resizingFrameDW) / 16) * 16)
                            const nh = Math.max(140, Math.round((frameRect.modelData.height + canvasRoot.resizingFrameDH) / 16) * 16)
                            canvasRoot.resizingFrameId = ""
                            canvasRoot.resizingFrameDW = 0
                            canvasRoot.resizingFrameDH = 0
                            canvasRoot.updateFrameRequested(frameRect.fid, { width: nw, height: nh })
                        }
                        onCanceled: {
                            canvasRoot.resizingFrameId = ""
                            canvasRoot.resizingFrameDW = 0
                            canvasRoot.resizingFrameDH = 0
                        }
                    }
                }
            }
        }
    }

    // Single viewport-sized Canvas for all Bezier cables + interactive linking preview
    // (28x smaller than world-sized bitmap: <1ms per frame, 100% reliable dashed & solid strokes, 0 ghost arrows)
    Canvas {
        id: cablesViewportCanvas
        objectName: "cablesViewportCanvas"
        anchors.fill: parent
        z: 3
        renderStrategy: Canvas.Cooperative

        function drawBezierCable(ctx, x1, y1, x2, y2, strokeColor, lineW, dashed) {
            const dx = Math.abs(x2 - x1)
            const ctrl = x2 >= x1 ? Math.max(48, dx * 0.45) : Math.max(96, dx * 0.35)
            const cx1 = x1 + ctrl
            const cy1 = y1
            const cx2 = x2 - ctrl
            const cy2 = y2

            ctx.save()
            ctx.beginPath()
            if (dashed && typeof ctx.setLineDash === "function") ctx.setLineDash([7, 5])
            ctx.strokeStyle = strokeColor
            ctx.lineWidth = lineW
            ctx.lineCap = "round"
            ctx.moveTo(x1, y1)
            ctx.bezierCurveTo(cx1, cy1, cx2, cy2, x2, y2)
            ctx.stroke()

            // Oriented arrowhead following the arrival tangent (cx2,cy2) -> (x2,y2)
            if (typeof ctx.setLineDash === "function") ctx.setLineDash([])
            const tx = x2 - cx2
            const ty = y2 - cy2
            const angle = (Math.abs(tx) < 0.001 && Math.abs(ty) < 0.001) ? 0 : Math.atan2(ty, tx)
            const headLen = 10
            const headAng = 0.46
            ctx.fillStyle = strokeColor
            ctx.beginPath()
            ctx.moveTo(x2, y2)
            ctx.lineTo(x2 - headLen * Math.cos(angle - headAng), y2 - headLen * Math.sin(angle - headAng))
            ctx.lineTo(x2 - headLen * Math.cos(angle + headAng), y2 - headLen * Math.sin(angle + headAng))
            ctx.closePath()
            ctx.fill()
            ctx.restore()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.setTransform(1, 0, 0, 1, 0, 0)
            ctx.clearRect(0, 0, width, height)
            ctx.save()
            ctx.translate(canvasRoot.panX, canvasRoot.panY)
            ctx.scale(canvasRoot.canvasZoom, canvasRoot.canvasZoom)

            const edges = canvasRoot.edgesList
            for (let i = 0; i < edges.length; ++i) {
                const e = edges[i]
                if (!e) continue
                const fromNode = e.from === "start" ? null : (canvasRoot.nodeById[e.from] || null)
                const toNode = canvasRoot.nodeById[e.to] || null
                if (!toNode || (e.from !== "start" && !fromNode)) continue

                const x1 = canvasRoot.outPortX(e.from)
                const y1 = canvasRoot.outPortY(e.from)
                const x2 = canvasRoot.inPortX(e.to)
                const y2 = canvasRoot.inPortY(e.to)

                const isSelected = canvasRoot.selectedEdgeId === e.id
                const isLive = canvasRoot.isLiveBranch && canvasRoot.runningNodeId === e.to
                const isDisabled = (fromNode && fromNode.enabled === false) || (toNode && toNode.enabled === false)
                const touchesSel = canvasRoot.isNodeSelected(e.from) || canvasRoot.isNodeSelected(e.to)

                const col = isLive ? "#22c55e"
                    : isSelected ? "#f59e0b"
                    : touchesSel ? String(canvasRoot.colors.accent)
                    : isDisabled ? Qt.rgba(canvasRoot.colors.muted.r, canvasRoot.colors.muted.g, canvasRoot.colors.muted.b, 0.38)
                    : Qt.rgba(canvasRoot.colors.text.r, canvasRoot.colors.text.g, canvasRoot.colors.text.b, 0.55)
                const lw = (isLive || isSelected) ? 3 : (touchesSel ? 2.5 : 2)
                drawBezierCable(ctx, x1, y1, x2, y2, col, lw, isDisabled)
            }

            if (canvasRoot.linkingActive && canvasRoot.linkSourceId !== "") {
                const sx = canvasRoot.outPortX(canvasRoot.linkSourceId)
                const sy = canvasRoot.outPortY(canvasRoot.linkSourceId)
                const tx = canvasRoot.linkHoverTargetId ? canvasRoot.inPortX(canvasRoot.linkHoverTargetId) : canvasRoot.linkCursorWorldX
                const ty = canvasRoot.linkHoverTargetId ? canvasRoot.inPortY(canvasRoot.linkHoverTargetId) : canvasRoot.linkCursorWorldY
                const pCol = canvasRoot.linkWouldCycle ? "#ef4444"
                    : (canvasRoot.linkHoverTargetId ? "#22c55e" : String(canvasRoot.colors.accent))
                drawBezierCable(ctx, sx, sy, tx, ty, pCol, 2.5, true)
            }

            ctx.restore()
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    // World layer: cable midpoint pills, Start node, Step cards
    Item {
        id: worldLayer
        x: canvasRoot.panX
        y: canvasRoot.panY
        width: 1
        height: 1
        z: 4
        scale: canvasRoot.canvasZoom
        transformOrigin: Item.TopLeft

        // Interactive midpoint pills (select cable / delay badge / delete × button)
        Repeater {
            model: canvasRoot.edgesList
            delegate: Item {
                id: edgeItem
                required property var modelData
                z: isSelectedEdge ? 14 : 6

                readonly property string edgeId: modelData.id
                readonly property string fromId: modelData.from
                readonly property string toId: modelData.to
                readonly property var fromNode: fromId === "start" ? null : (canvasRoot.nodeById[fromId] || null)

                readonly property real x1: canvasRoot.outPortX(fromId)
                readonly property real y1: canvasRoot.outPortY(fromId)
                readonly property real x2: canvasRoot.inPortX(toId)
                readonly property real y2: canvasRoot.inPortY(toId)
                readonly property real ctrl: x2 >= x1 ? Math.max(48, Math.abs(x2 - x1) * 0.45) : Math.max(96, Math.abs(x2 - x1) * 0.35)
                readonly property real cx1: x1 + ctrl
                readonly property real cy1: y1
                readonly property real cx2: x2 - ctrl
                readonly property real cy2: y2
                readonly property real midX: 0.125 * x1 + 0.375 * cx1 + 0.375 * cx2 + 0.125 * x2
                readonly property real midY: 0.125 * y1 + 0.375 * cy1 + 0.375 * cy2 + 0.125 * y2

                readonly property bool isSelectedEdge: canvasRoot.selectedEdgeId === edgeId
                readonly property int delayMs: (fromNode && fromNode.delayMs > 0) ? fromNode.delayMs : 0
                readonly property color strokeCol: isSelectedEdge ? "#f59e0b" : canvasRoot.colors.accent

                // Interactive midpoint pill (select cable / delay badge / delete × button)
                Rectangle {
                    id: edgeMidPill
                    x: edgeItem.midX - width * 0.5
                    y: edgeItem.midY - height * 0.5
                    implicitWidth: edgeMidRow.implicitWidth + 10
                    implicitHeight: 20
                    radius: 10
                    visible: edgeItem.isSelectedEdge || edgeItem.delayMs > 0 || midHover.containsMouse
                    color: edgeItem.isSelectedEdge ? "#f59e0b" : canvasRoot.colors.panel
                    border.width: 1
                    border.color: edgeItem.isSelectedEdge ? "#f59e0b" : edgeItem.strokeCol

                    MouseArea {
                        id: midHover
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            canvasRoot.forceActiveFocus()
                            canvasRoot.selectionChangedRequested([], edgeItem.edgeId)
                        }
                    }

                    RowLayout {
                        id: edgeMidRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            visible: edgeItem.delayMs > 0
                            text: "+" + MacroReg.formatDuration(edgeItem.delayMs)
                            color: edgeItem.isSelectedEdge ? "#111827" : canvasRoot.colors.text
                            font.pixelSize: 10
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                        Rectangle {
                            visible: edgeItem.isSelectedEdge || midHover.containsMouse
                            width: 16; height: 16; radius: 8
                            color: cutBtnMouse.containsMouse ? "#dc2626" : "#ef4444"
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: "#ffffff"
                                font.pixelSize: 11
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                            MouseArea {
                                id: cutBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: canvasRoot.disconnectEdgeRequested(edgeItem.edgeId)
                            }
                        }
                    }
                }
            }
        }

        // Fixed Start / Trigger Node
        Rectangle {
            id: startNode
            objectName: "macroStartNode"
            x: canvasRoot.startNodeX
            y: canvasRoot.startNodeY
            width: canvasRoot.startNodeWidth
            height: canvasRoot.startNodeHeight
            z: 5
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

            // Start node Output Port (left-drag to link, right-click to disconnect)
            Rectangle {
                width: 14; height: 14; radius: 7
                anchors.right: parent.right
                anchors.rightMargin: -7
                anchors.verticalCenter: parent.verticalCenter
                color: startOutMouse.containsMouse || (canvasRoot.linkingActive && canvasRoot.linkSourceId === "start")
                    ? "#22c55e" : canvasRoot.colors.accent
                border.width: 2
                border.color: canvasRoot.colors.panel

                MouseArea {
                    id: startOutMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.CrossCursor
                    onPressed: mouse => {
                        canvasRoot.forceActiveFocus()
                        if (mouse.button === Qt.RightButton) {
                            const outEdge = canvasRoot.edgesList.find(e => e.from === "start")
                            if (outEdge) canvasRoot.disconnectEdgeRequested(outEdge.id)
                            return
                        }
                        const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                        canvasRoot.linkingActive = true
                        canvasRoot.linkSourceId = "start"
                        canvasRoot.linkCursorWorldX = pt.x
                        canvasRoot.linkCursorWorldY = pt.y
                        canvasRoot.linkHoverTargetId = ""
                        canvasRoot.linkWouldCycle = false
                    }
                    onPositionChanged: mouse => {
                        if (!canvasRoot.linkingActive) return
                        const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                        canvasRoot.linkCursorWorldX = pt.x
                        canvasRoot.linkCursorWorldY = pt.y
                        const target = canvasRoot.findTargetNodeAt(pt.x, pt.y, "start")
                        canvasRoot.linkHoverTargetId = target
                        canvasRoot.linkWouldCycle = false
                    }
                    onReleased: {
                        if (canvasRoot.linkingActive && canvasRoot.linkHoverTargetId && !canvasRoot.linkWouldCycle) {
                            canvasRoot.connectEdgeRequested("start", canvasRoot.linkHoverTargetId)
                        }
                        canvasRoot.linkingActive = false
                        canvasRoot.linkSourceId = ""
                        canvasRoot.linkHoverTargetId = ""
                        canvasRoot.linkWouldCycle = false
                    }
                    onCanceled: {
                        canvasRoot.linkingActive = false
                        canvasRoot.linkSourceId = ""
                        canvasRoot.linkHoverTargetId = ""
                        canvasRoot.linkWouldCycle = false
                    }
                }
            }
        }

        // Step Node Cards
        Repeater {
            model: canvasRoot.nodesList
            delegate: Rectangle {
                id: nodeCard
                required property var modelData
                required property int index
                objectName: "macroNodeCard-" + modelData.id

                readonly property string nid: modelData.id
                readonly property bool isSelected: canvasRoot.isNodeSelected(nid)
                readonly property bool isEnabled: modelData.enabled !== false
                readonly property int execOrder: canvasRoot.connectedOrder[nid] !== undefined ? canvasRoot.connectedOrder[nid] : -1
                readonly property bool isConnected: execOrder >= 0
                readonly property bool isLiveNode: canvasRoot.isLiveBranch && canvasRoot.runningNodeId === nid
                readonly property bool isLinkTarget: canvasRoot.linkingActive && canvasRoot.linkHoverTargetId === nid
                readonly property string catId: typeof canvasRoot.categoryForActionFn === "function"
                    ? canvasRoot.categoryForActionFn(modelData.actionType) : "system"
                readonly property color catCol: typeof canvasRoot.categoryColorFn === "function"
                    ? canvasRoot.categoryColorFn(catId) : canvasRoot.colors.accent
                readonly property string catLbl: typeof canvasRoot.categoryLabelFn === "function"
                    ? canvasRoot.categoryLabelFn(catId) : catId

                x: canvasRoot.nodeVisualX(nid)
                y: canvasRoot.nodeVisualY(nid)
                width: canvasRoot.nodeWidth
                implicitHeight: Math.max(canvasRoot.nodeBaseHeight, nodeCol.implicitHeight + 8)
                height: implicitHeight
                z: (canvasRoot.isDraggingNodes && canvasRoot.liveDragMap[nid]) ? 22 : (isSelected ? 12 : 4)
                radius: 10
                opacity: !isEnabled ? 0.48 : (isConnected ? 1.0 : 0.78)
                color: isLiveNode ? Qt.rgba(0.13, 0.77, 0.37, 0.16)
                    : isSelected ? canvasRoot.colors.selected : canvasRoot.colors.panel
                border.width: (isSelected || isLiveNode || isLinkTarget) ? 2 : 1
                border.color: (isLinkTarget && canvasRoot.linkWouldCycle) ? "#ef4444"
                    : (isLiveNode || isLinkTarget) ? "#22c55e"
                    : isSelected ? canvasRoot.colors.accent : canvasRoot.colors.border

                onHeightChanged: canvasRoot.setNodeHeight(nid, height)
                Component.onCompleted: canvasRoot.setNodeHeight(nid, height)

                // Click ANYWHERE inside the card selects it (without moving it)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => {
                        const additive = !!(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                        canvasRoot.selectSingleNode(nodeCard.nid, additive)
                    }
                }

                ColumnLayout {
                    id: nodeCol
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    spacing: 0

                    // Title bar — ONLY handle for dragging the node (or the whole multi-selection)
                    Rectangle {
                        id: titleBar
                        objectName: "macroNodeTitleBar-" + nodeCard.nid
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: 9
                        color: Qt.rgba(nodeCard.catCol.r, nodeCard.catCol.g, nodeCard.catCol.b, 0.24)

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
                            property bool dragMoved: false
                            property var dragGroupIds: []

                            onPressed: mouse => {
                                canvasRoot.forceActiveFocus()
                                const additive = !!(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                                if (additive) {
                                    canvasRoot.selectSingleNode(nodeCard.nid, true)
                                    dragGroupIds = []
                                    return
                                }
                                if (!nodeCard.isSelected) {
                                    canvasRoot.selectSingleNode(nodeCard.nid, false)
                                    dragGroupIds = [nodeCard.nid]
                                } else {
                                    dragGroupIds = canvasRoot.selectedNodeIds.slice()
                                }
                                const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                                startWorldX = pt.x
                                startWorldY = pt.y
                                dragMoved = false
                            }

                            onPositionChanged: mouse => {
                                if (!pressed || dragGroupIds.length === 0) return
                                const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                                const dx = pt.x - startWorldX
                                const dy = pt.y - startWorldY
                                if (!dragMoved && (Math.abs(dx) > 3 || Math.abs(dy) > 3)) {
                                    dragMoved = true
                                    const dmap = Object.create(null)
                                    for (let i = 0; i < dragGroupIds.length; ++i) dmap[dragGroupIds[i]] = true
                                    canvasRoot.liveDragMap = dmap
                                    canvasRoot.isDraggingNodes = true
                                }
                                if (dragMoved) {
                                    canvasRoot.liveDragDeltaX = dx
                                    canvasRoot.liveDragDeltaY = dy
                                }
                            }

                            onReleased: {
                                if (dragMoved) {
                                    const posMap = Object.create(null)
                                    for (let i = 0; i < dragGroupIds.length; ++i) {
                                        const id = dragGroupIds[i]
                                        const n = canvasRoot.nodeById[id]
                                        const bx = (n && n.ui) ? n.ui.x : 224
                                        const by = (n && n.ui) ? n.ui.y : 72
                                        posMap[id] = {
                                            x: Math.max(0, Math.round((bx + canvasRoot.liveDragDeltaX) / 16) * 16),
                                            y: Math.max(0, Math.round((by + canvasRoot.liveDragDeltaY) / 16) * 16)
                                        }
                                    }
                                    canvasRoot.isDraggingNodes = false
                                    canvasRoot.liveDragMap = ({})
                                    canvasRoot.liveDragDeltaX = 0
                                    canvasRoot.liveDragDeltaY = 0
                                    canvasRoot.moveNodesRequested(posMap)
                                }
                                dragGroupIds = []
                            }

                            onCanceled: {
                                canvasRoot.isDraggingNodes = false
                                canvasRoot.liveDragMap = ({})
                                canvasRoot.liveDragDeltaX = 0
                                canvasRoot.liveDragDeltaY = 0
                                dragGroupIds = []
                            }
                        }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 6 }
                            spacing: 6

                            Rectangle {
                                width: 18; height: 18; radius: 9
                                color: nodeCard.isLiveNode ? "#22c55e"
                                    : (nodeCard.isConnected ? nodeCard.catCol : canvasRoot.colors.muted)
                                Text {
                                    anchors.centerIn: parent
                                    text: nodeCard.isConnected ? String(nodeCard.execOrder + 1) : "–"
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
                                onClicked: canvasRoot.toggleNodesEnabledRequested([nodeCard.nid], !nodeCard.isEnabled)
                            }
                            StudioButton {
                                implicitWidth: 20; implicitHeight: 20; font.pixelSize: 10
                                leftPadding: 0; rightPadding: 0
                                text: "⧉"
                                enabled: canvasRoot.nodesList.length < MacroReg.MAX_STEPS
                                onClicked: canvasRoot.duplicateNodesRequested([nodeCard.nid])
                            }
                            StudioButton {
                                implicitWidth: 20; implicitHeight: 20; font.pixelSize: 11
                                leftPadding: 0; rightPadding: 0
                                text: "×"
                                onClicked: canvasRoot.removeNodesRequested([nodeCard.nid])
                            }
                        }
                    }

                    // Card body (clicking anywhere here falls through to card MouseArea to select!)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.margins: 10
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
                            visible: !!(nodeCard.modelData.note || !nodeCard.isEnabled || !nodeCard.isConnected)
                            Layout.fillWidth: true
                            text: {
                                const parts = []
                                if (!nodeCard.isConnected) parts.push(canvasRoot.tr("macroEditor.node.unlinkedTag", null, "Non reliée"))
                                if (!nodeCard.isEnabled) parts.push(canvasRoot.tr("macroEditor.stepDisabledTag", null, "Désactivée"))
                                if (nodeCard.modelData.note) parts.push(String(nodeCard.modelData.note))
                                return parts.join(" · ")
                            }
                            color: !nodeCard.isConnected ? "#f59e0b" : canvasRoot.colors.muted
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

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
                                        canvasRoot.selectSingleNode(nodeCard.nid, false)
                                        const p = Object.assign({}, nodeCard.modelData.params || ({}), { ms: modelData.ms })
                                        canvasRoot.updateNodeParamsRequested(nodeCard.nid, p)
                                    }
                                }
                            }
                        }
                    }
                }

                // Input Port (left center) — right-click disconnects incoming link
                Rectangle {
                    width: 14; height: 14; radius: 7
                    anchors.left: parent.left
                    anchors.leftMargin: -7
                    anchors.verticalCenter: parent.verticalCenter
                    color: (nodeCard.isLinkTarget && canvasRoot.linkWouldCycle) ? "#ef4444"
                        : nodeCard.isLinkTarget ? "#22c55e" : canvasRoot.colors.surface
                    border.width: 2
                    border.color: (nodeCard.isLinkTarget && canvasRoot.linkWouldCycle) ? "#ef4444"
                        : nodeCard.isLinkTarget ? "#22c55e" : nodeCard.catCol

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        acceptedButtons: Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const inEdge = canvasRoot.edgesList.find(e => e.to === nodeCard.nid)
                            if (inEdge) canvasRoot.disconnectEdgeRequested(inEdge.id)
                        }
                    }
                }

                // Output Port (right center) — left-drag to link, right-click to disconnect
                Rectangle {
                    width: 14; height: 14; radius: 7
                    anchors.right: parent.right
                    anchors.rightMargin: -7
                    anchors.verticalCenter: parent.verticalCenter
                    color: outPortMouse.containsMouse || (canvasRoot.linkingActive && canvasRoot.linkSourceId === nodeCard.nid)
                        ? "#22c55e" : nodeCard.catCol
                    border.width: 2
                    border.color: canvasRoot.colors.panel

                    MouseArea {
                        id: outPortMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.CrossCursor
                        onPressed: mouse => {
                            canvasRoot.forceActiveFocus()
                            if (mouse.button === Qt.RightButton) {
                                const outEdge = canvasRoot.edgesList.find(e => e.from === nodeCard.nid)
                                if (outEdge) canvasRoot.disconnectEdgeRequested(outEdge.id)
                                return
                            }
                            const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                            canvasRoot.linkingActive = true
                            canvasRoot.linkSourceId = nodeCard.nid
                            canvasRoot.linkCursorWorldX = pt.x
                            canvasRoot.linkCursorWorldY = pt.y
                            canvasRoot.linkHoverTargetId = ""
                            canvasRoot.linkWouldCycle = false
                        }
                        onPositionChanged: mouse => {
                            if (!canvasRoot.linkingActive) return
                            const pt = mapToItem(worldLayer, mouse.x, mouse.y)
                            canvasRoot.linkCursorWorldX = pt.x
                            canvasRoot.linkCursorWorldY = pt.y
                            const target = canvasRoot.findTargetNodeAt(pt.x, pt.y, nodeCard.nid)
                            canvasRoot.linkHoverTargetId = target
                            canvasRoot.linkWouldCycle = target ? MacroReg.wouldCreateCycle(canvasRoot.edgesList, nodeCard.nid, target) : false
                        }
                        onReleased: {
                            if (canvasRoot.linkingActive && canvasRoot.linkHoverTargetId && !canvasRoot.linkWouldCycle) {
                                canvasRoot.connectEdgeRequested(nodeCard.nid, canvasRoot.linkHoverTargetId)
                            }
                            canvasRoot.linkingActive = false
                            canvasRoot.linkSourceId = ""
                            canvasRoot.linkHoverTargetId = ""
                            canvasRoot.linkWouldCycle = false
                        }
                        onCanceled: {
                            canvasRoot.linkingActive = false
                            canvasRoot.linkSourceId = ""
                            canvasRoot.linkHoverTargetId = ""
                            canvasRoot.linkWouldCycle = false
                        }
                    }
                }
            }
        }
    }

    // Marquee / Box-selection overlay rectangle
    Rectangle {
        visible: canvasRoot.boxSelecting
        x: Math.min(canvasRoot.boxStartX, canvasRoot.boxCurX)
        y: Math.min(canvasRoot.boxStartY, canvasRoot.boxCurY)
        width: Math.abs(canvasRoot.boxCurX - canvasRoot.boxStartX)
        height: Math.abs(canvasRoot.boxCurY - canvasRoot.boxStartY)
        z: 35
        radius: 3
        color: Qt.rgba(canvasRoot.colors.accent.r, canvasRoot.colors.accent.g, canvasRoot.colors.accent.b, 0.16)
        border.width: 1.5
        border.color: canvasRoot.colors.accent
    }

    // Empty hint overlay
    Rectangle {
        visible: canvasRoot.nodesList.length === 0
        anchors.centerIn: parent
        implicitWidth: Math.min(340, parent.width - 40)
        implicitHeight: emptyHintCol.implicitHeight + 24
        radius: 10
        color: Qt.rgba(canvasRoot.colors.panel.r, canvasRoot.colors.panel.g, canvasRoot.colors.panel.b, 0.92)
        border.width: 1
        border.color: canvasRoot.colors.border
        z: 20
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

    // Multi-selection floating action bar (top-left)
    Rectangle {
        visible: Array.isArray(canvasRoot.selectedNodeIds) && canvasRoot.selectedNodeIds.length > 1
        anchors { top: parent.top; left: parent.left; margins: 10 }
        implicitHeight: 32
        implicitWidth: multiRow.implicitWidth + 14
        radius: 8
        color: Qt.rgba(canvasRoot.colors.panel.r, canvasRoot.colors.panel.g, canvasRoot.colors.panel.b, 0.94)
        border.width: 1.5
        border.color: canvasRoot.colors.accent
        z: 30
        RowLayout {
            id: multiRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                text: canvasRoot.tr("macroEditor.node.multiSelected", { count: canvasRoot.selectedNodeIds.length }, canvasRoot.selectedNodeIds.length + " cartes")
                color: canvasRoot.colors.accentText
                font.pixelSize: 11
                font.bold: true
                textFormat: Text.PlainText
            }
            StudioButton {
                objectName: "macroNodeConnectSelectedBtn"
                implicitHeight: 24; font.pixelSize: 11
                highlighted: true
                text: "⛓ " + canvasRoot.tr("macroEditor.node.connectSelected", null, "Relier (L)")
                onClicked: canvasRoot.connectSelectedNodesRequested(canvasRoot.selectedNodeIds.slice())
            }
            StudioButton {
                objectName: "macroNodeGroupSelectedBtn"
                implicitHeight: 24; font.pixelSize: 11
                text: "▢ " + canvasRoot.tr("macroEditor.node.groupSelected", null, "Grouper")
                onClicked: canvasRoot.createFrameRequested(canvasRoot.selectedNodeIds.slice(), NaN, NaN)
            }
            StudioButton {
                implicitHeight: 24; font.pixelSize: 11
                text: "⎘ " + canvasRoot.tr("macroEditor.node.copy", null, "Copier")
                onClicked: canvasRoot.copyNodesRequested(canvasRoot.selectedNodeIds.slice())
            }
            StudioButton {
                implicitHeight: 24; font.pixelSize: 11
                text: "⧉ " + canvasRoot.tr("macroEditor.duplicateMacro", null, "Dupliquer")
                onClicked: canvasRoot.duplicateNodesRequested(canvasRoot.selectedNodeIds.slice())
            }
            StudioButton {
                implicitHeight: 24; font.pixelSize: 11
                text: "× " + canvasRoot.tr("macroEditor.deleteMacro", null, "Supprimer")
                onClicked: canvasRoot.removeNodesRequested(canvasRoot.selectedNodeIds.slice())
            }
        }
    }

    // Floating canvas toolbar (top-right): Zoom, Auto-Align, Frame All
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
                onClicked: canvasRoot.setZoomAt(canvasRoot.canvasZoom - 0.1)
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
                onClicked: canvasRoot.setZoomAt(canvasRoot.canvasZoom + 0.1)
            }
            Rectangle { width: 1; height: 16; color: canvasRoot.colors.border }
            StudioButton {
                objectName: "macroNodeAutoLayoutBtn"
                implicitHeight: 24; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.autoLayout", null, "Aligner")
                enabled: canvasRoot.nodesList.length > 0
                onClicked: canvasRoot.autoLayoutRequested()
            }
            StudioButton {
                implicitHeight: 24; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.resetView", null, "Centrer")
                onClicked: canvasRoot.frameAll()
            }
            StudioButton {
                objectName: "macroNodeToggleMinimapBtn"
                implicitHeight: 24; font.pixelSize: 11
                highlighted: canvasRoot.showMinimap
                text: canvasRoot.tr("macroEditor.node.minimapBtn", null, "Carte")
                onClicked: canvasRoot.showMinimap = !canvasRoot.showMinimap
            }
        }
    }

    // Interactive Minimap (bottom-right)
    Rectangle {
        id: minimapContainer
        objectName: "macroNodeMinimap"
        visible: canvasRoot.showMinimap && canvasRoot.nodesList.length > 0
        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
        width: 184
        height: 116
        radius: 8
        z: 30
        color: Qt.rgba(canvasRoot.colors.panel.r, canvasRoot.colors.panel.g, canvasRoot.colors.panel.b, 0.90)
        border.width: 1
        border.color: canvasRoot.colors.border
        clip: true

        function computeBounds() {
            let minX = canvasRoot.startNodeX - 40
            let minY = canvasRoot.startNodeY - 40
            let maxX = canvasRoot.startNodeX + canvasRoot.startNodeWidth + 40
            let maxY = canvasRoot.startNodeY + canvasRoot.startNodeHeight + 40
            for (let i = 0; i < canvasRoot.nodesList.length; ++i) {
                const n = canvasRoot.nodesList[i]
                const nx = canvasRoot.nodeVisualX(n.id)
                const ny = canvasRoot.nodeVisualY(n.id)
                const nh = canvasRoot.nodeHeight(n.id)
                if (nx - 40 < minX) minX = nx - 40
                if (ny - 40 < minY) minY = ny - 40
                if (nx + canvasRoot.nodeWidth + 40 > maxX) maxX = nx + canvasRoot.nodeWidth + 40
                if (ny + nh + 40 > maxY) maxY = ny + nh + 40
            }
            for (let j = 0; j < canvasRoot.framesList.length; ++j) {
                const f = canvasRoot.framesList[j]
                if (f.x - 20 < minX) minX = f.x - 20
                if (f.y - 20 < minY) minY = f.y - 20
                if (f.x + f.width + 20 > maxX) maxX = f.x + f.width + 20
                if (f.y + f.height + 20 > maxY) maxY = f.y + f.height + 20
            }
            const spanW = Math.max(480, maxX - minX)
            const spanH = Math.max(300, maxY - minY)
            const scale = Math.min((width - 12) / spanW, (height - 12) / spanH)
            const offX = (width - spanW * scale) * 0.5 - minX * scale
            const offY = (height - spanH * scale) * 0.5 - minY * scale
            return { scale: scale, offX: offX, offY: offY }
        }

        function panToMinimapPoint(mx, my) {
            const b = computeBounds()
            const worldX = (mx - b.offX) / b.scale
            const worldY = (my - b.offY) / b.scale
            canvasRoot.panX = canvasRoot.width * 0.5 - worldX * canvasRoot.canvasZoom
            canvasRoot.panY = canvasRoot.height * 0.5 - worldY * canvasRoot.canvasZoom
        }

        Canvas {
            id: minimapCanvas
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const b = minimapContainer.computeBounds()

                // Frames
                for (let f = 0; f < canvasRoot.framesList.length; ++f) {
                    const fr = canvasRoot.framesList[f]
                    ctx.fillStyle = Qt.rgba(0.39, 0.40, 0.95, 0.16)
                    ctx.strokeStyle = fr.color || "#6366f1"
                    ctx.lineWidth = 1
                    ctx.fillRect(b.offX + fr.x * b.scale, b.offY + fr.y * b.scale, fr.width * b.scale, fr.height * b.scale)
                    ctx.strokeRect(b.offX + fr.x * b.scale, b.offY + fr.y * b.scale, fr.width * b.scale, fr.height * b.scale)
                }

                // Start node
                ctx.fillStyle = String(canvasRoot.colors.accent)
                ctx.fillRect(
                    b.offX + canvasRoot.startNodeX * b.scale,
                    b.offY + canvasRoot.startNodeY * b.scale,
                    Math.max(6, canvasRoot.startNodeWidth * b.scale),
                    Math.max(4, canvasRoot.startNodeHeight * b.scale)
                )

                // Step nodes
                for (let i = 0; i < canvasRoot.nodesList.length; ++i) {
                    const n = canvasRoot.nodesList[i]
                    const nx = canvasRoot.nodeVisualX(n.id)
                    const ny = canvasRoot.nodeVisualY(n.id)
                    const nh = canvasRoot.nodeHeight(n.id)
                    const catId = typeof canvasRoot.categoryForActionFn === "function" ? canvasRoot.categoryForActionFn(n.actionType) : "system"
                    const catCol = typeof canvasRoot.categoryColorFn === "function" ? canvasRoot.categoryColorFn(catId) : canvasRoot.colors.accent
                    const isSel = canvasRoot.isNodeSelected(n.id)
                    const isLive = canvasRoot.isLiveBranch && canvasRoot.runningNodeId === n.id
                    ctx.fillStyle = isLive ? "#22c55e" : String(catCol)
                    const rx = b.offX + nx * b.scale
                    const ry = b.offY + ny * b.scale
                    const rw = Math.max(8, canvasRoot.nodeWidth * b.scale)
                    const rh = Math.max(5, nh * b.scale)
                    ctx.fillRect(rx, ry, rw, rh)
                    if (isSel) {
                        ctx.strokeStyle = "#ffffff"
                        ctx.lineWidth = 1.2
                        ctx.strokeRect(rx, ry, rw, rh)
                    }
                }

                // Current viewport rectangle
                const vpWorldX = -canvasRoot.panX / canvasRoot.canvasZoom
                const vpWorldY = -canvasRoot.panY / canvasRoot.canvasZoom
                const vpWorldW = canvasRoot.width / canvasRoot.canvasZoom
                const vpWorldH = canvasRoot.height / canvasRoot.canvasZoom
                ctx.strokeStyle = String(canvasRoot.colors.accent)
                ctx.fillStyle = Qt.rgba(canvasRoot.colors.accent.r, canvasRoot.colors.accent.g, canvasRoot.colors.accent.b, 0.12)
                ctx.lineWidth = 1.2
                const vx = b.offX + vpWorldX * b.scale
                const vy = b.offY + vpWorldY * b.scale
                const vw = vpWorldW * b.scale
                const vh = vpWorldH * b.scale
                ctx.fillRect(vx, vy, vw, vh)
                ctx.strokeRect(vx, vy, vw, vh)
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => minimapContainer.panToMinimapPoint(mouse.x, mouse.y)
            onPositionChanged: mouse => { if (pressed) minimapContainer.panToMinimapPoint(mouse.x, mouse.y) }
        }
    }

    // Right-click canvas context menu
    Popup {
        id: contextMenuPopup
        objectName: "macroNodeContextMenu"
        width: 224
        padding: 6
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            radius: 9
            color: canvasRoot.colors.panel
            border.width: 1.5
            border.color: canvasRoot.colors.accent
        }
        contentItem: ColumnLayout {
            spacing: 4
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                enabled: canvasRoot.nodesList.length < MacroReg.MAX_STEPS
                text: "+ " + canvasRoot.tr("macroEditor.node.ctxAddDelay", null, "Pause (1 s) ici")
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.addNodeAtRequested("macro_delay", { ms: 1000 }, canvasRoot.ctxWorldX, canvasRoot.ctxWorldY)
                }
            }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                enabled: canvasRoot.nodesList.length < MacroReg.MAX_STEPS
                text: "+ " + canvasRoot.tr("macroEditor.node.ctxAddPulse", null, "Aller-retour OBS ici")
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.addNodeAtRequested("obs_source_pulse", { ms: 2000 }, canvasRoot.ctxWorldX, canvasRoot.ctxWorldY)
                }
            }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                text: "+ " + canvasRoot.tr("macroEditor.node.ctxOpenCatalog", null, "Ouvrir le catalogue…")
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.openCatalogRequested()
                }
            }
            StudioButton {
                visible: canvasRoot.canPaste
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                highlighted: true
                text: "📋 " + canvasRoot.tr("macroEditor.node.ctxPasteHere", null, "Coller ici (Ctrl+V)")
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.pasteNodesRequested(canvasRoot.ctxWorldX, canvasRoot.ctxWorldY)
                }
            }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                text: "▢ " + (canvasRoot.selectedNodeIds.length > 0
                    ? canvasRoot.tr("macroEditor.node.ctxGroupSelection", null, "Grouper la sélection")
                    : canvasRoot.tr("macroEditor.node.ctxAddFrame", null, "Nouveau groupe ici"))
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.createFrameRequested(canvasRoot.selectedNodeIds.slice(), canvasRoot.ctxWorldX, canvasRoot.ctxWorldY)
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: canvasRoot.colors.border }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 26; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.ctxSelectAll", null, "Tout sélectionner (Ctrl+A)")
                enabled: canvasRoot.nodesList.length > 0
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.selectionChangedRequested(canvasRoot.nodesList.map(n => n.id), "")
                }
            }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 26; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.autoLayout", null, "Aligner")
                enabled: canvasRoot.nodesList.length > 0
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.autoLayoutRequested()
                }
            }
            StudioButton {
                Layout.fillWidth: true; implicitHeight: 26; font.pixelSize: 11
                text: canvasRoot.tr("macroEditor.node.resetView", null, "Centrer")
                onClicked: {
                    contextMenuPopup.close()
                    canvasRoot.frameAll()
                }
            }
        }
    }

    // Subtle bottom-left helper tip
    Rectangle {
        visible: canvasRoot.nodesList.length > 0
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
            text: canvasRoot.tr("macroEditor.node.dragTip", null, "Titre = déplacer · Fond gauche = sélection multiple · Clic droit/milieu = panoramique · Clic câble = couper")
            color: canvasRoot.colors.muted
            font.pixelSize: 10
            textFormat: Text.PlainText
        }
    }

    StudioColorPickerPopup {
        id: macroFrameColorPicker
        property string targetFrameId: ""
        i18n: canvasRoot.i18n
        function openForFrame(fid, currentColor) {
            targetFrameId = fid
            openWithColor(currentColor, {
                title: canvasRoot.tr("macroEditor.frame.colorTitle", null, "Couleur du cadre"),
                fallback: "#6366f1",
                allowEmpty: false,
                swatches: MacroReg.DEFAULT_MACRO_COLORS
            })
        }
        onColorPicked: hex => {
            if (targetFrameId) canvasRoot.updateFrameRequested(targetFrameId, { color: hex })
        }
    }
}

import QtQuick

// Responsive multi-column masonry container for Studio settings cards.
// Automatically reduces the column count as available width shrinks and lets
// child cards animate smoothly via `animateLayout` (disabled on initial paint).
Item {
    id: grid
    property int maxColumns: 3
    property int minColumnWidth: 290
    property int spacing: 12
    property bool animate: true

    readonly property int columns: Math.max(
        1,
        Math.min(
            Math.max(1, maxColumns),
            Math.floor((Math.max(0, width) + spacing) / Math.max(1, minColumnWidth + spacing))
        )
    )
    property bool _settled: false
    readonly property bool animateLayout: animate && _settled

    property var _boundChildren: []

    function _scheduleRelayout() {
        if (!relayoutTimer.running) relayoutTimer.start()
    }

    function _bindChildren() {
        const next = []
        for (let i = 0; i < children.length; ++i) {
            const c = children[i]
            if (!c || c === relayoutTimer) continue
            next.push(c)
            if (_boundChildren.indexOf(c) < 0) {
                if (c.visibleChanged) c.visibleChanged.connect(grid._scheduleRelayout)
                if (c.implicitHeightChanged) c.implicitHeightChanged.connect(grid._scheduleRelayout)
            }
        }
        _boundChildren = next
    }

    function relayout() {
        if (width <= 0) return
        const cols = Math.max(1, columns)
        const colW = Math.max(120, Math.floor((width - spacing * (cols - 1)) / cols))
        const colHeights = []
        for (let i = 0; i < cols; ++i) colHeights.push(0)

        let placed = 0
        for (let i = 0; i < children.length; ++i) {
            const c = children[i]
            if (!c || c === relayoutTimer || !c.visible) continue
            // Pick the shortest column for clean masonry balancing
            let bestCol = 0
            for (let k = 1; k < cols; ++k) {
                if (colHeights[k] < colHeights[bestCol]) bestCol = k
            }
            c.width = colW
            c.x = bestCol * (colW + spacing)
            c.y = colHeights[bestCol]
            const h = Math.max(0, c.implicitHeight || c.height || 0)
            colHeights[bestCol] += h + spacing
            placed += 1
        }

        let maxH = 0
        for (let k = 0; k < cols; ++k) {
            if (colHeights[k] > maxH) maxH = colHeights[k]
        }
        implicitHeight = placed > 0 ? Math.max(0, maxH - spacing) : 0
        if (!_settled && width > 0 && placed > 0) {
            Qt.callLater(function() { grid._settled = true })
        }
    }

    Timer {
        id: relayoutTimer
        interval: 1
        repeat: false
        onTriggered: grid.relayout()
    }

    onWidthChanged: relayout()
    onColumnsChanged: relayout()
    onSpacingChanged: relayout()
    onVisibleChanged: {
        if (visible) {
            _settled = false
            relayout()
        }
    }
    onChildrenChanged: {
        _bindChildren()
        _scheduleRelayout()
    }
    Component.onCompleted: {
        _bindChildren()
        relayout()
    }
}

import QtQuick
import QtQuick.Controls

// Shared drag handle + auto-recenter controller for Studio Popup / Dialog windows.
// Place inside the dialog's header bar (behind interactive buttons) and bind `dialog`
// to the owning Popup/Dialog (which must NOT use anchors.centerIn).
MouseArea {
    id: handle
    required property var dialog
    property bool userMoved: false
    property real startContainerX: 0
    property real startContainerY: 0
    property real startDlgX: 0
    property real startDlgY: 0

    readonly property var containerItem: {
        if (!dialog) return null
        if (dialog.parent && dialog.parent.width > 0 && dialog.parent.height > 0)
            return dialog.parent
        return dialog.Overlay && dialog.Overlay.overlay ? dialog.Overlay.overlay : null
    }
    readonly property real containerWidth: containerItem ? containerItem.width : 1280
    readonly property real containerHeight: containerItem ? containerItem.height : 800

    function recenter() {
        if (!dialog) return
        userMoved = false
        const cw = containerWidth
        const ch = containerHeight
        const dw = Number.isFinite(dialog.width) && dialog.width > 0 ? dialog.width : dialog.implicitWidth
        const dh = Number.isFinite(dialog.height) && dialog.height > 0 ? dialog.height : dialog.implicitHeight
        dialog.x = Math.max(0, Math.round((cw - dw) / 2))
        dialog.y = Math.max(0, Math.round((ch - dh) / 2))
    }

    function clampToBounds() {
        if (!dialog) return
        const dw = Number.isFinite(dialog.width) && dialog.width > 0 ? dialog.width : dialog.implicitWidth
        const dh = Number.isFinite(dialog.height) && dialog.height > 0 ? dialog.height : dialog.implicitHeight
        const maxX = Math.max(0, containerWidth - dw)
        const maxY = Math.max(0, containerHeight - dh)
        dialog.x = Math.max(0, Math.min(maxX, Math.round(dialog.x)))
        dialog.y = Math.max(0, Math.min(maxY, Math.round(dialog.y)))
    }

    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

    onPressed: function(mouse) {
        if (!dialog || !containerItem) return
        const pt = mapToItem(containerItem, mouse.x, mouse.y)
        startContainerX = pt.x
        startContainerY = pt.y
        startDlgX = dialog.x
        startDlgY = dialog.y
    }

    onPositionChanged: function(mouse) {
        if (!pressed || !dialog || !containerItem) return
        const pt = mapToItem(containerItem, mouse.x, mouse.y)
        const dw = Number.isFinite(dialog.width) && dialog.width > 0 ? dialog.width : dialog.implicitWidth
        const dh = Number.isFinite(dialog.height) && dialog.height > 0 ? dialog.height : dialog.implicitHeight
        const maxX = Math.max(0, containerWidth - dw)
        const maxY = Math.max(0, containerHeight - dh)
        dialog.x = Math.max(0, Math.min(maxX, Math.round(startDlgX + (pt.x - startContainerX))))
        dialog.y = Math.max(0, Math.min(maxY, Math.round(startDlgY + (pt.y - startContainerY))))
        userMoved = true
    }

    onDoubleClicked: recenter()

    onContainerWidthChanged: {
        if (!dialog || !dialog.visible) return
        if (!userMoved) recenter()
        else clampToBounds()
    }
    onContainerHeightChanged: {
        if (!dialog || !dialog.visible) return
        if (!userMoved) recenter()
        else clampToBounds()
    }

    Connections {
        target: handle.dialog
        ignoreUnknownSignals: true
        function onAboutToShow() {
            handle.recenter()
            Qt.callLater(handle.recenter)
        }
        function onWidthChanged() {
            if (handle.dialog && handle.dialog.visible && !handle.userMoved) handle.recenter()
        }
        function onHeightChanged() {
            if (handle.dialog && handle.dialog.visible && !handle.userMoved) handle.recenter()
        }
    }
}

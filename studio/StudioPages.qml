import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: editorPage
    readonly property var editorColors: StudioPalette.forItem(editorPage)
    required property var win
    required property real viewportHeight
    signal deletePageRequested()
    signal resetRequested()

    readonly property int collapsedPagesWidth: 48
    property real expandedPagesWidth: 224
    property real animatedPagesWidth: 224
    property bool pagesCollapsed: !!(win && win.pageListCollapsed)
    property bool inspectorOnLeft: !!(win && win.inspectorOnLeft)
    readonly property bool canvasMaximized: !!(win && win.canvasMaximized)
    property bool pagesAnimating: false
    property bool inspectorMovedToLeft: false

    Component.onCompleted: {
        animatedPagesWidth = pagesCollapsed ? collapsedPagesWidth : expandedPagesWidth
        if (inspectorOnLeft && !inspectorMovedToLeft) {
            pagesSplit.moveItem(2, 1)
            inspectorMovedToLeft = true
        }
    }

    function togglePagesCollapsed() {
        const nextCollapsed = !pagesCollapsed
        if (nextCollapsed && pagesPane.width >= 224)
            expandedPagesWidth = Math.max(224, Math.min(310, Math.round(pagesPane.width)))
        pagesWidthAnim.stop()
        pagesAnimating = true
        pagesCollapsed = nextCollapsed
        if (win && typeof win.pageListCollapsed === "boolean")
            win.pageListCollapsed = nextCollapsed
        pagesWidthAnim.from = pagesPane.width > 0 ? pagesPane.width : animatedPagesWidth
        pagesWidthAnim.to = nextCollapsed ? collapsedPagesWidth : expandedPagesWidth
        pagesWidthAnim.restart()
    }

    function toggleInspectorSide() {
        const nextLeft = !inspectorOnLeft
        const oldInspectorX = inspectorPane.x
        const oldCanvasX = canvasPane.x
        inspectorFlipAnim.stop()
        inspectorShift.x = 0
        canvasShift.x = 0

        if (nextLeft && !inspectorMovedToLeft) {
            pagesSplit.moveItem(2, 1)
            inspectorMovedToLeft = true
        } else if (!nextLeft && inspectorMovedToLeft) {
            pagesSplit.moveItem(1, 2)
            inspectorMovedToLeft = false
        }
        inspectorOnLeft = nextLeft
        if (win && typeof win.inspectorOnLeft === "boolean")
            win.inspectorOnLeft = nextLeft

        Qt.callLater(function() {
            const dxInspector = oldInspectorX - inspectorPane.x
            const dxCanvas = oldCanvasX - canvasPane.x
            if (Math.abs(dxInspector) < 1 && Math.abs(dxCanvas) < 1) return
            inspectorShiftAnim.from = dxInspector
            canvasShiftAnim.from = dxCanvas
            inspectorShift.x = dxInspector
            canvasShift.x = dxCanvas
            inspectorFlipAnim.restart()
        })
    }

    NumberAnimation {
        id: pagesWidthAnim
        target: editorPage
        property: "animatedPagesWidth"
        duration: 210
        easing.type: Easing.OutCubic
        onFinished: editorPage.pagesAnimating = false
    }

    ParallelAnimation {
        id: inspectorFlipAnim
        NumberAnimation {
            id: inspectorShiftAnim
            target: inspectorShift
            property: "x"
            to: 0
            duration: 240
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: canvasShiftAnim
            target: canvasShift
            property: "x"
            to: 0
            duration: 240
            easing.type: Easing.OutCubic
        }
    }

    spacing: 10
    Item {
        id: pagesWorkspace
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        SplitView {
            id: pagesSplit
            objectName: "studioPagesSplit"
            anchors.fill: parent
            orientation: Qt.Horizontal
            handle: Rectangle {
                readonly property bool isPagesHandle: x <= pagesPane.x + pagesPane.width + 8
                readonly property bool lockHandle: editorPage.canvasMaximized || ((editorPage.pagesCollapsed || editorPage.pagesAnimating) && isPagesHandle)
                implicitWidth: editorPage.canvasMaximized ? 0 : 6
                visible: !editorPage.canvasMaximized
                enabled: !lockHandle
                color: !lockHandle && (SplitHandle.pressed || SplitHandle.hovered)
                    ? editorPage.editorColors.accent
                    : editorPage.editorColors.bg
            }
            StudioPageList {
                id: pagesPane
                win: editorPage.win
                visible: !editorPage.canvasMaximized
                collapsed: editorPage.pagesCollapsed
                onCollapseToggled: editorPage.togglePagesCollapsed()
                onDeletePageRequested: editorPage.deletePageRequested()
                SplitView.preferredWidth: editorPage.canvasMaximized ? 0 : editorPage.animatedPagesWidth
                SplitView.minimumWidth: editorPage.canvasMaximized ? 0 : ((editorPage.pagesCollapsed || editorPage.pagesAnimating) ? editorPage.collapsedPagesWidth : 224)
                SplitView.maximumWidth: editorPage.canvasMaximized ? 0 : ((!editorPage.pagesAnimating && editorPage.pagesCollapsed) ? editorPage.collapsedPagesWidth : 310)
            }
            StudioCanvasCatalog {
                id: canvasPane
                win: editorPage.win; viewportHeight: editorPage.viewportHeight
                SplitView.fillWidth: true; SplitView.minimumWidth: 400
                transform: Translate { id: canvasShift; x: 0 }
            }
            StudioWidgetProperties {
                id: inspectorPane
                win: editorPage.win
                visible: !editorPage.canvasMaximized
                inspectorOnLeft: editorPage.inspectorOnLeft
                onToggleSideRequested: editorPage.toggleInspectorSide()
                SplitView.preferredWidth:332; SplitView.minimumWidth:292; SplitView.maximumWidth:462
                transform: Translate { id: inspectorShift; x: 0 }
            }
        }
    }
}

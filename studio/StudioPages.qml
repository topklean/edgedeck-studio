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

    readonly property int collapsedPagesWidth: 38
    property real expandedPagesWidth: 200
    property real animatedPagesWidth: 200
    property bool pagesCollapsed: !!(win && win.pageListCollapsed)
    property bool inspectorOnLeft: !!(win && win.inspectorOnLeft)
    property bool pagesAnimating: false
    property bool inspectorMovedToLeft: false
    property bool pagesFlyoutOpen: false
    readonly property bool flyoutShouldStayOpen: pagesCollapsed && !pagesAnimating && (pagesPane.railHovered || flyoutHover.hovered || flyoutPageList.interactionBusy)

    Component.onCompleted: {
        animatedPagesWidth = pagesCollapsed ? collapsedPagesWidth : expandedPagesWidth
        if (inspectorOnLeft && !inspectorMovedToLeft) {
            pagesSplit.moveItem(2, 1)
            inspectorMovedToLeft = true
        }
    }

    onVisibleChanged: {
        if (!visible) {
            flyoutOpenTimer.stop()
            flyoutCloseTimer.stop()
            pagesFlyoutOpen = false
        }
    }

    onPagesCollapsedChanged: {
        if (!pagesCollapsed) {
            flyoutOpenTimer.stop()
            flyoutCloseTimer.stop()
            pagesFlyoutOpen = false
        }
    }

    onFlyoutShouldStayOpenChanged: {
        if (!pagesCollapsed || pagesAnimating) {
            flyoutOpenTimer.stop()
            flyoutCloseTimer.stop()
            pagesFlyoutOpen = false
            return
        }
        if (flyoutShouldStayOpen) {
            flyoutCloseTimer.stop()
            if (!pagesFlyoutOpen) flyoutOpenTimer.restart()
        } else {
            flyoutOpenTimer.stop()
            if (pagesFlyoutOpen) flyoutCloseTimer.restart()
        }
    }

    Timer {
        id: flyoutOpenTimer
        interval: 80
        repeat: false
        onTriggered: if (editorPage.flyoutShouldStayOpen) editorPage.pagesFlyoutOpen = true
    }

    Timer {
        id: flyoutCloseTimer
        interval: 160
        repeat: false
        onTriggered: if (!editorPage.flyoutShouldStayOpen) editorPage.pagesFlyoutOpen = false
    }

    function togglePagesCollapsed() {
        const nextCollapsed = !pagesCollapsed
        flyoutOpenTimer.stop()
        flyoutCloseTimer.stop()
        pagesFlyoutOpen = false
        if (nextCollapsed && pagesPane.width >= 180)
            expandedPagesWidth = Math.max(180, Math.min(300, Math.round(pagesPane.width)))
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

    spacing:10
    RowLayout {
        Layout.fillWidth:true
        Text { text:"Pages et widgets"; font.pixelSize:24; font.bold:true; color:editorPage.editorColors.text }
        Item { Layout.fillWidth:true }
        Text { text:"Édition en direct"; color:editorPage.editorColors.muted; font.pixelSize:13 }
        StudioButton { text:"Gérer les favoris Twitch"; onClicked:win.openFavoriteManager() }
        StudioButton { text:"Enregistrer"; onClicked:win.store.save() }
    }
    Item {
        id: pagesWorkspace
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        SplitView {
            id: pagesSplit
            objectName: "studioPagesSplit"
            anchors.fill: parent
            orientation:Qt.Horizontal
            handle: Rectangle {
                readonly property bool isPagesHandle: x <= pagesPane.x + pagesPane.width + 8
                readonly property bool hideHandle: (editorPage.pagesCollapsed || editorPage.pagesAnimating) && isPagesHandle
                implicitWidth: hideHandle ? 0 : 6
                visible: !hideHandle
                enabled: !hideHandle
                color: !hideHandle && (SplitHandle.pressed || SplitHandle.hovered)
                    ? editorPage.editorColors.accent
                    : editorPage.editorColors.bg
            }
            StudioPageList {
                id: pagesPane
                win: editorPage.win
                collapsed: editorPage.pagesCollapsed
                onCollapseToggled: editorPage.togglePagesCollapsed()
                onDeletePageRequested: editorPage.deletePageRequested()
                SplitView.preferredWidth: editorPage.animatedPagesWidth
                SplitView.minimumWidth: (editorPage.pagesCollapsed || editorPage.pagesAnimating) ? editorPage.collapsedPagesWidth : 180
                SplitView.maximumWidth: (!editorPage.pagesAnimating && editorPage.pagesCollapsed) ? editorPage.collapsedPagesWidth : 300
            }
            StudioCanvasCatalog {
                id: canvasPane
                win: editorPage.win; viewportHeight: editorPage.viewportHeight
                SplitView.fillWidth:true; SplitView.minimumWidth:400
                transform: Translate { id: canvasShift; x: 0 }
            }
            StudioWidgetProperties {
                id: inspectorPane
                win: editorPage.win
                inspectorOnLeft: editorPage.inspectorOnLeft
                onToggleSideRequested: editorPage.toggleInspectorSide()
                SplitView.preferredWidth:320; SplitView.minimumWidth:280; SplitView.maximumWidth:450
                transform: Translate { id: inspectorShift; x: 0 }
            }
        }

        // Hover-activated flyout overlay when the page column is collapsed.
        Item {
            id: pagesFlyout
            objectName: "pagesHoverFlyout"
            z: 50
            anchors { top: parent.top; bottom: parent.bottom }
            width: Math.max(210, Math.min(300, Math.round(editorPage.expandedPagesWidth)))
            x: editorPage.pagesFlyoutOpen ? 0 : -width
            opacity: editorPage.pagesFlyoutOpen ? 1.0 : 0.0
            visible: editorPage.pagesCollapsed && opacity > 0.01
            enabled: editorPage.pagesCollapsed && editorPage.pagesFlyoutOpen

            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            HoverHandler {
                id: flyoutHover
                enabled: editorPage.pagesCollapsed && editorPage.pagesFlyoutOpen
            }

            // Absorb clicks on empty areas of the flyout so they never leak to the canvas beneath.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: false
            }

            StudioPageList {
                id: flyoutPageList
                objectName: "pagesFlyoutList"
                anchors.fill: parent
                win: editorPage.win
                collapsed: false
                overlayMode: true
                onCollapseToggled: editorPage.togglePagesCollapsed()
                onDeletePageRequested: editorPage.deletePageRequested()
            }

            // Soft right drop shadow separating the floating overlay from underlying panels.
            Rectangle {
                anchors { top: parent.top; bottom: parent.bottom; left: parent.right }
                width: 12
                visible: editorPage.pagesFlyoutOpen
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#45000000" }
                    GradientStop { position: 1.0; color: "#00000000" }
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth:true; visible:!win.store.ready
        Item { Layout.fillWidth:true }
        StudioButton { visible:!win.store.ready; text:"Réinitialiser la configuration"; onClicked:editorPage.resetRequested() }
    }
}

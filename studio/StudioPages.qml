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
    Rectangle {
        id: secondaryDisplayBanner
        objectName: "secondaryDisplayBanner"
        readonly property string editedOutput: editorPage.win && editorPage.win.service && typeof editorPage.win.service.editingDisplay === "function"
            ? editorPage.win.service.editingDisplay() : ""
        readonly property string primaryOutput: editorPage.win && editorPage.win.service && editorPage.win.service.outputName
            ? editorPage.win.service.outputName : ""
        visible: editedOutput.length > 0 && primaryOutput.length > 0 && editedOutput !== primaryOutput
        Layout.fillWidth: true
        implicitHeight: 38
        radius: 6
        color: editorPage.editorColors.selected
        border.width: 1
        border.color: editorPage.editorColors.accent
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            spacing: 10
            Text {
                Layout.fillWidth: true
                text: "Écran édité dans ce profil : " + secondaryDisplayBanner.editedOutput
                      + " (" + (editorPage.win.store ? editorPage.win.store.canvasCols : 64) + " × " + (editorPage.win.store ? editorPage.win.store.canvasRows : 18) + ")"
                color: editorPage.editorColors.accentText
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            StudioButton {
                objectName: "returnPrimaryDisplayButton"
                text: "Revenir à " + secondaryDisplayBanner.primaryOutput
                font.pixelSize: 12
                onClicked: {
                    if (editorPage.win && editorPage.win.service && typeof editorPage.win.service.editDisplayInStudio === "function")
                        editorPage.win.service.editDisplayInStudio(secondaryDisplayBanner.primaryOutput, 64, 18)
                }
            }
        }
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
            orientation: Qt.Horizontal
            handle: Rectangle {
                readonly property bool isPagesHandle: x <= pagesPane.x + pagesPane.width + 8
                readonly property bool lockHandle: (editorPage.pagesCollapsed || editorPage.pagesAnimating) && isPagesHandle
                implicitWidth: 6
                enabled: !lockHandle
                color: !lockHandle && (SplitHandle.pressed || SplitHandle.hovered)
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
                SplitView.minimumWidth: (editorPage.pagesCollapsed || editorPage.pagesAnimating) ? editorPage.collapsedPagesWidth : 224
                SplitView.maximumWidth: (!editorPage.pagesAnimating && editorPage.pagesCollapsed) ? editorPage.collapsedPagesWidth : 310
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
                inspectorOnLeft: editorPage.inspectorOnLeft
                onToggleSideRequested: editorPage.toggleInspectorSide()
                SplitView.preferredWidth:332; SplitView.minimumWidth:292; SplitView.maximumWidth:462
                transform: Translate { id: inspectorShift; x: 0 }
            }
        }
    }
}

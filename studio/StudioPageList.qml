import QtQuick
import "StudioPalette.js" as StudioPalette
import "PageReorder.js" as PageReorder
import QtQuick.Controls
import QtQuick.Layouts

StudioSection {
    id: listPanel
    readonly property var editorColors: StudioPalette.forItem(listPanel)
    required property var win
    theme: listPanel.editorColors
    signal deletePageRequested()

    readonly property int rowHeight: 40
    readonly property int rowSpacing: 6
    readonly property int rowStride: rowHeight + rowSpacing

    function createPage(monitoring) {
        const previous = win.store.currentPage
        if (monitoring) win.store.addMonitoringPreset()
        else win.store.addPage()
        if (win.store.currentPage === previous) return
        pageList.positionViewAtEnd()
        win.restoreSelectionFocus()
    }

    Layout.preferredWidth:210; Layout.fillHeight:true
    ColumnLayout {
        anchors.fill:parent; anchors.margins:9; spacing:6
        StudioHeading { theme: listPanel.editorColors; text:"PAGES" }
        Item {
            id: pageListContainer
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            Layout.preferredHeight: 160
            clip: true

            property bool dragActive: false
            property bool dragMoved: false
            property string dragPid: ""
            property string dragName: ""
            property int dragFromIndex: -1
            property int dragDropSlot: -1
            property int dragTargetIndex: -1
            property real dragStartY: 0
            property real dragPointerY: 0
            property real dragPressOffsetY: 20

            readonly property bool hasEffectiveDrop: dragActive && dragMoved && dragTargetIndex >= 0 && dragTargetIndex !== dragFromIndex
            readonly property real dropIndicatorCenterY: PageReorder.indicatorCenterY(dragDropSlot, win.store.pages.count, listPanel.rowHeight, listPanel.rowSpacing) - pageList.contentY

            function updateDropTarget(pointerY) {
                const count = win.store.pages.count
                const contentPos = pointerY + pageList.contentY
                const slot = PageReorder.slotForY(contentPos, count, listPanel.rowStride)
                dragDropSlot = slot
                dragTargetIndex = PageReorder.targetIndexForSlot(dragFromIndex, slot, count)
            }

            function beginDrag(pid, name, index, pointerY, offsetY) {
                if (!win.store.ready || win.store.pages.count <= 1) return false
                dragActive = true
                dragMoved = false
                dragPid = pid
                dragName = name
                dragFromIndex = index
                dragStartY = pointerY
                dragPointerY = pointerY
                dragPressOffsetY = Math.max(0, Math.min(listPanel.rowHeight, offsetY))
                updateDropTarget(pointerY)
                return true
            }

            function moveDrag(pointerY) {
                if (!dragActive) return
                dragPointerY = pointerY
                if (!dragMoved && Math.abs(pointerY - dragStartY) >= 4)
                    dragMoved = true
                updateDropTarget(pointerY)
            }

            function finishDrag(commit) {
                if (!dragActive) return
                const pid = dragPid
                const target = dragTargetIndex
                const moved = dragMoved
                resetDrag()
                if (commit && moved && target >= 0 && win.store.movePageTo) {
                    win.store.movePageTo(pid, target)
                } else if (commit && !moved && pid && win.store.choosePage) {
                    win.store.choosePage(pid)
                    win.store.selectedWidget = ""
                }
            }

            function resetDrag() {
                dragActive = false
                dragMoved = false
                dragPid = ""
                dragName = ""
                dragFromIndex = -1
                dragDropSlot = -1
                dragTargetIndex = -1
            }

            Connections {
                target: win.store.pages
                function onCountChanged() {
                    if (pageListContainer.dragActive && pageListContainer.dragFromIndex >= win.store.pages.count)
                        pageListContainer.resetDrag()
                }
            }

            Timer {
                id: autoScrollTimer
                interval: 16
                repeat: true
                running: pageListContainer.dragActive && pageListContainer.dragMoved && pageList.contentHeight > pageList.height
                onTriggered: {
                    const edge = 26
                    const maxY = Math.max(0, pageList.contentHeight - pageList.height)
                    let delta = 0
                    if (pageListContainer.dragPointerY < edge)
                        delta = -Math.ceil((edge - pageListContainer.dragPointerY) * 0.35)
                    else if (pageListContainer.dragPointerY > pageList.height - edge)
                        delta = Math.ceil((pageListContainer.dragPointerY - (pageList.height - edge)) * 0.35)
                    if (delta === 0) return
                    const nextY = Math.max(0, Math.min(maxY, pageList.contentY + delta))
                    if (nextY !== pageList.contentY) {
                        pageList.contentY = nextY
                        pageListContainer.updateDropTarget(pageListContainer.dragPointerY)
                    }
                }
            }

            ListView {
                id: pageList
                anchors.fill: parent
                clip: true
                model: win.store.pages
                spacing: listPanel.rowSpacing
                interactive: !pageListContainer.dragActive

                move: Transition {
                    NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                }
                moveDisplaced: Transition {
                    NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                }

                delegate: Item {
                    id: pageRow
                    required property int index
                    required property string pid
                    required property string name
                    readonly property bool isDragged: pageListContainer.dragActive && pageListContainer.dragMoved && pageListContainer.dragPid === pid
                    readonly property bool canReorder: win.store.ready && win.store.pages.count > 1

                    width: pageList.width
                    height: listPanel.rowHeight
                    ListView.delayRemove: pageListContainer.dragActive && pageListContainer.dragPid === pid
                    opacity: isDragged ? 0.32 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    StudioNavButton {
                        id: pageButton
                        objectName: "pageNav_" + pageRow.pid
                        anchors.fill: parent
                        leftPadding: 28
                        text: pageRow.name
                        selected: pageRow.pid === win.store.currentPage
                        onClicked: {
                            win.store.choosePage(pageRow.pid)
                            win.store.selectedWidget = ""
                            forceActiveFocus()
                        }
                        Keys.onPressed: event => {
                            if (activeFocus && selected && !win.store.selectedWidget)
                                win.deleteKey(event, "page", pageRow.pid)
                        }
                    }

                    // Six-dot drag handle positioned in front of the page name.
                    Item {
                        id: handleZone
                        objectName: "pageDragHandle_" + pageRow.pid
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; leftMargin: 5 }
                        width: 22
                        opacity: pageRow.canReorder ? 1.0 : 0.35

                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            rowSpacing: 3
                            columnSpacing: 3
                            Repeater {
                                model: 6
                                Rectangle {
                                    width: 3
                                    height: 3
                                    radius: 1.5
                                    color: (dragHandle.containsMouse || pageRow.isDragged)
                                        ? listPanel.editorColors.accent
                                        : listPanel.editorColors.muted
                                }
                            }
                        }

                        MouseArea {
                            id: dragHandle
                            anchors.fill: parent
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
                }
                ScrollBar.vertical: ScrollBar {}
            }

            // Horizontal drop indicator centered between the target neighboring pages.
            Item {
                id: dropIndicator
                objectName: "pageDropIndicator"
                z: 15
                anchors { left: parent.left; right: parent.right }
                height: 6
                y: Math.max(0, Math.min(pageListContainer.height - height, Math.round(pageListContainer.dropIndicatorCenterY - height / 2)))
                opacity: pageListContainer.hasEffectiveDrop ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Behavior on y {
                    enabled: dropIndicator.opacity > 0.05
                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    height: 2
                    radius: 1
                    color: listPanel.editorColors.accent
                }
                Rectangle {
                    anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                    width: 6
                    height: 6
                    radius: 3
                    color: listPanel.editorColors.accent
                }
                Rectangle {
                    anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                    width: 6
                    height: 6
                    radius: 3
                    color: listPanel.editorColors.accent
                }
            }

            // Floating preview of the dragged page following the pointer.
            Rectangle {
                id: dragGhost
                objectName: "pageDragGhost"
                z: 20
                visible: pageListContainer.dragActive && pageListContainer.dragMoved
                width: pageList.width
                height: listPanel.rowHeight
                y: Math.max(0, Math.min(pageListContainer.height - height, Math.round(pageListContainer.dragPointerY - pageListContainer.dragPressOffsetY)))
                radius: 6
                color: listPanel.editorColors.surface
                border.width: 1.5
                border.color: listPanel.editorColors.accent
                opacity: 0.94

                Row {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                    spacing: 9
                    Grid {
                        anchors.verticalCenter: parent.verticalCenter
                        columns: 2
                        rowSpacing: 3
                        columnSpacing: 3
                        Repeater {
                            model: 6
                            Rectangle {
                                width: 3
                                height: 3
                                radius: 1.5
                                color: listPanel.editorColors.accent
                            }
                        }
                    }
                    Text {
                        width: Math.max(0, dragGhost.width - 38)
                        anchors.verticalCenter: parent.verticalCenter
                        text: pageListContainer.dragName
                        color: listPanel.editorColors.text
                        font.pixelSize: 13
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }
        }
        StudioButton { Layout.fillWidth:true; objectName:"newPageButton"; text:"+ Nouvelle page"; onClicked:listPanel.createPage(false) }
        StudioFieldLabel { theme:listPanel.editorColors; text:"Nom de la page" }
        TextField { id:pageTitle; Layout.fillWidth:true; placeholderText:"Nom de la page"; text:win.pageName(); onEditingFinished:win.store.renamePage(text) }
        RowLayout {
            Layout.fillWidth:true
            StudioButton { text:"↑"; Layout.fillWidth:true; onClicked:win.store.movePage(-1) }
            StudioButton { text:"↓"; Layout.fillWidth:true; onClicked:win.store.movePage(1) }
            StudioButton { text:"Suppr."; enabled:win.store.pages.count>1; onClicked:listPanel.deletePageRequested()
                Keys.onPressed: event => win.deleteKey(event, "page", win.store.currentPage) }
        }
        StudioButton { Layout.fillWidth:true; objectName:"monitoringPageButton"; text:"+ Exemple Monitoring"; enabled:win.store.ready; onClicked:listPanel.createPage(true) }
        StudioSmallText { theme: listPanel.editorColors; text:"Ajoute une page de monitoring sans remplacer les autres." }
        StudioSmallText { theme: listPanel.editorColors; text:"Swipe horizontal sur l’EDGE. Dans le mixeur : horizontal = page, vertical = volume." }
    }
}

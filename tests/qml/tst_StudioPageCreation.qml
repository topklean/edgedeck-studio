import QtQuick
import QtTest
import "../../studio" as Studio

Item {
    width: 400; height: 620
    id: rootItem
    QtObject {
        id: host
        property bool visible: true
        property bool pagesTab: true
        property real uiScale: 1.2
        property var service: QtObject {
            property var profiles: QtObject { property int revision: 0 }
            property var mockDecks: []
            property string currentEdited: "DP-3"
            property var editCalls: []
            function activeDeckDisplayList() { return mockDecks }
            function editingDisplay() { return currentEdited }
            function editDisplayInStudio(name, cols, rows) {
                editCalls = editCalls.concat([[name, cols, rows]])
                currentEdited = name
                profiles.revision++
                return true
            }
        }
        property var store: QtObject {
            property bool ready: true
            property int revision: 1
            property string configPath: "/tmp/mock/dashboard.json"
            property var globalSettings: ({confirmDeletion:true})
            property var pages: ListModel { ListElement {pid:"p1";name:"One"} }
            function addPage(){appendPage("normal")}
            function addMonitoringPreset(){appendPage("monitor")}
            function appendPage(prefix){
                if(pages.count>=3)return
                currentPage=prefix+pages.count
                pages.append({pid:currentPage,name:currentPage})
                selectedWidget=""
            }
            function renamePage(value, id){
                const pid = id === undefined ? currentPage : id
                const i = pageIndex(pid)
                if (i < 0 || !value || !value.trim()) return false
                pages.setProperty(i, "name", value.trim())
                revision++
                return true
            }
            function duplicatePage(id){
                const pid = id === undefined ? currentPage : id
                const i = pageIndex(pid)
                if (i < 0 || pages.count >= 10) return ""
                const newPid = "copy" + pages.count
                pages.insert(i + 1, {pid: newPid, name: pages.get(i).name + " (copie)"})
                currentPage = newPid
                selectedWidget = ""
                revision++
                return newPid
            }
            function pageIndex(id){
                for (let i = 0; i < pages.count; ++i)
                    if (pages.get(i).pid === id) return i
                return -1
            }
            function choosePage(id){
                if (pageIndex(id) >= 0) currentPage = id
            }
            function movePageTo(id, to){
                const from = pageIndex(id)
                if (!ready || from < 0 || to < 0 || to >= pages.count || from === to) return false
                pages.move(from, to, 1)
                revision++
                return true
            }
            function movePage(delta){
                return movePageTo(currentPage, pageIndex(currentPage) + delta)
            }
            function widget(id){return {pid:"p1",label:"test"}}
            function items(pid){return [1]}
            property string selectedWidget: ""
            property string currentPage: "p1"
        }
        property string target: ""
        function pageName(){return store.currentPage}
        function restoreSelectionFocus() { selectionFocus.restore() }
        function deleteKey(event,kind,id) {
            if (event.key === Qt.Key_Delete) target = kind + "/" + id
        }
    }
    Studio.StudioSelectionFocus { id: selectionFocus; win: host }
    Studio.StudioPageList { id: panel; anchors.fill: parent; win: host }
    TestCase {
        name: "StudioPageCreation"
        when: windowShown
        function add(label, expected) {
            host.target = ""
            const button = findChild(panel, label)
            verify(!!button)
            button.forceActiveFocus()
            mouseClick(button)
            compare(selectionFocus.activeFocus, expected !== "")
            keyClick(Qt.Key_Delete)
            compare(host.target, expected)
        }
        function test_creation() {
            host.store.selectedWidget = "previous"
            add("newPageButton", "page/normal1")
            add("monitoringPageButton", "page/monitor2")
            add("newPageButton", "")
        }
        function test_drag_handle_reorder_and_indicator() {
            while (host.store.pages.count < 3) host.store.addPage()
            const p0 = host.store.pages.get(0).pid
            const p1 = host.store.pages.get(1).pid
            const p2 = host.store.pages.get(2).pid
            const handle = findChild(panel, "pageDragHandle_" + p0)
            const row1Visual = findChild(panel, "pageRowVisual_" + p1)
            const row2Visual = findChild(panel, "pageRowVisual_" + p2)
            const originShadow = findChild(panel, "pageOriginShadow")
            const targetShadow = findChild(panel, "pageTargetShadow")
            const hoverOverlay = findChild(panel, "pageHoverActions_" + p0)
            const hoverTimer = hoverOverlay ? hoverOverlay.hoverDelayTimer : null
            verify(!!handle)
            verify(!!row1Visual)
            verify(!!row2Visual)
            verify(!!originShadow)
            verify(!!targetShadow)
            verify(!!hoverOverlay)
            verify(!!hoverTimer)
            compare(hoverTimer.interval, 2000)
            compare(originShadow.visible, false)
            compare(targetShadow.visible, false)

            const stride = panel.rowStride
            mousePress(handle, handle.width / 2, handle.height / 2, Qt.LeftButton)
            // Start dragging: origin slot becomes shaded immediately.
            mouseMove(handle, handle.width / 2, handle.height / 2 + 8)
            tryVerify(() => originShadow.visible && originShadow.opacity > 0.5)
            // Move past p1 (ghostTop >= 1.5 * stride -> visual slot 2): origin slot 0 stays empty (p1 stays at y=0),
            // target slot 2 opens at y=2*stride and p2 shifts down by +stride to visual slot 3.
            mouseMove(handle, handle.width / 2, handle.height / 2 + Math.round(stride * 1.65))
            tryVerify(() => targetShadow.visible && targetShadow.opacity > 0.5)
            tryCompare(originShadow, "y", 0)
            tryCompare(targetShadow, "y", 2 * stride)
            tryCompare(row1Visual, "y", 0)
            tryCompare(row2Visual, "y", stride)
            // Hover actions must remain hidden during drag.
            compare(hoverOverlay.enabled, false)
            mouseRelease(handle, handle.width / 2, handle.height / 2 + Math.round(stride * 1.65), Qt.LeftButton)

            // Wait for smooth settle-to-target animation to finish, commit reorder and clear shadows.
            tryVerify(() => host.store.pages.get(0).pid === p1 && host.store.pages.get(1).pid === p0)
            compare(host.store.pages.get(2).pid, p2)
            tryCompare(originShadow, "visible", false)
            tryCompare(targetShadow, "visible", false)

            // Drag p2 (index 2) UP to slot 1: p0 (index 1) must jump over origin slot 2 (+2*stride to slot 3)
            // so the origin shadow at y=2*stride is never filled by another button.
            const handle2 = findChild(panel, "pageDragHandle_" + p2)
            const row0VisualAfter = findChild(panel, "pageRowVisual_" + p0)
            verify(!!handle2)
            verify(!!row0VisualAfter)
            mousePress(handle2, handle2.width / 2, handle2.height / 2, Qt.LeftButton)
            mouseMove(handle2, handle2.width / 2, handle2.height / 2 - Math.round(stride * 0.65))
            tryVerify(() => originShadow.visible && originShadow.opacity > 0.5)
            tryVerify(() => targetShadow.visible && targetShadow.opacity > 0.5)
            tryCompare(originShadow, "y", 2 * stride)
            tryCompare(targetShadow, "y", stride)
            tryCompare(row0VisualAfter, "y", 2 * stride)
            mouseRelease(handle2, handle2.width / 2, handle2.height / 2 - Math.round(stride * 0.65), Qt.LeftButton)

            tryVerify(() => host.store.pages.get(0).pid === p1 && host.store.pages.get(1).pid === p2 && host.store.pages.get(2).pid === p0)
            tryCompare(originShadow, "visible", false)
            tryCompare(targetShadow, "visible", false)
        }
        function test_inline_rename_and_duplicate_toolbar() {
            while (host.store.pages.count < 2) host.store.addPage()
            const pid = host.store.pages.get(0).pid
            const renameBtn = findChild(panel, "pageRenameButton_" + pid)
            const inlineField = findChild(panel, "pageInlineRenameField_" + pid)
            verify(!!renameBtn)
            verify(!!inlineField)
            compare(inlineField.visible, false)
            tryCompare(renameBtn, "visible", true)

            mouseClick(renameBtn)
            tryCompare(inlineField, "visible", true)
            inlineField.text = "Stream OBS"
            keyClick(Qt.Key_Return)
            tryCompare(inlineField, "visible", false)
            compare(host.store.pages.get(0).name, "Stream OBS")

            host.store.choosePage(pid)
            const before = host.store.pages.count
            const dupBtn = findChild(panel, "duplicatePageButton")
            verify(!!dupBtn)
            mouseClick(dupBtn)
            compare(host.store.pages.count, before + 1)
            compare(host.store.pages.get(1).name, "Stream OBS (copie)")
        }
        function test_deck_display_selector_adaptive_buttons_and_combo() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const selector = findChild(panel, "pageListDeckDisplaySelector")
            const btnRow = findChild(panel, "pageListDeckDisplayButtons")
            const combo = findChild(panel, "pageListDeckDisplayCombo")
            verify(!!selector && !!btnRow && !!combo)

            // 1 single active Deck display -> hidden (choice 3.1)
            host.service.mockDecks = [{name:"DP-3", model:"XENEON EDGE", primary:true, fullscreen:true, canvasCols:64, canvasRows:18}]
            host.service.currentEdited = "DP-3"
            host.service.profiles.revision++
            compare(selector.visible, false)

            // 2 active Deck displays on wide column (400px) -> buttons visible, combo hidden
            host.service.mockDecks = [
                {name:"DP-3", model:"XENEON EDGE", primary:true, fullscreen:true, canvasCols:64, canvasRows:18},
                {name:"DP-1", model:"Monitor", primary:false, fullscreen:false, canvasCols:64, canvasRows:36}
            ]
            host.service.profiles.revision++
            compare(selector.visible, true)
            compare(btnRow.visible, true)
            compare(combo.visible, false)

            tryVerify(() => {
                const b = findChild(panel, "pageListDeckBtn_DP-1")
                return !!b && b.visible && b.x > 0 && b.width > 50 && b.height > 0
            })
            const dp1Btn = findChild(panel, "pageListDeckBtn_DP-1")
            host.service.editCalls = []
            mouseClick(dp1Btn)
            compare(host.service.editCalls.length, 1)
            compare(host.service.editCalls[0][0], "DP-1")
            compare(host.service.editCalls[0][1], 64)
            compare(host.service.editCalls[0][2], 36)
            compare(panel.editedDeckDisplay, "DP-1")

            // Narrow width (224px) with 3 displays -> automatically switches to themed StudioComboBox
            rootItem.width = 224
            host.service.mockDecks = [
                {name:"DP-3", model:"XENEON EDGE", primary:true, fullscreen:true, canvasCols:64, canvasRows:18},
                {name:"HDMI-A-1", model:"Monitor A", primary:false, fullscreen:false, canvasCols:64, canvasRows:36},
                {name:"HDMI-A-2", model:"Monitor B", primary:false, fullscreen:true, canvasCols:64, canvasRows:27}
            ]
            host.service.profiles.revision++
            tryVerify(() => selector.visible && !btnRow.visible && combo.visible)
            compare(combo.popupZoom, 1.2)
            compare(combo.editorColors.text, panel.editorColors.text)

            // Reset
            rootItem.width = 400
            host.service.mockDecks = []
            host.service.currentEdited = "DP-3"
            host.service.profiles.revision++
            tryCompare(selector, "visible", false)
        }
    }
}

import QtQuick

// A sibling of the editor controls so Delete never bubbles here from a text field.
Item {
    required property var win
    readonly property bool inEditor: win.visible && win.pagesTab

    function restore() {
        if (inEditor) forceActiveFocus(Qt.OtherFocusReason)
    }

    Component.onCompleted: restore()
    onInEditorChanged: if (inEditor) restore()

    Keys.onPressed: event => {
        if (!activeFocus || !inEditor || !win.store.ready) return
        if (typeof win.clipboardKey === "function" && win.clipboardKey(event)) return
        if (typeof win.nudgeKey === "function" && win.nudgeKey(event)) return
        if (Array.isArray(win.store.selectedWidgets) && win.store.selectedWidgets.length > 1) win.deleteKey(event, "widgets", win.store.selectedWidgets)
        else if (win.store.selectedWidget) win.deleteKey(event, "widget", win.store.selectedWidget)
        else win.deleteKey(event, "page", win.store.currentPage)
    }
}

import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts
import "../core/PropertyEdit.js" as EditLogic

TextField {
    id: editor
    readonly property var editorColors: StudioPalette.forItem(editor)
    property var win: null
    property string roleName: ""
    property bool numeric: false
    property int low: 0
    property int high: 64
    property string editingId: ""
    property bool dirty: false
    readonly property bool boundToWidget: !!(win && win.store && roleName)
    readonly property var modelValue: {
        if (!boundToWidget) return undefined
        win.store.revision
        return win.selected ? win.selected[roleName] : numeric ? low : ""
    }
    enabled: boundToWidget ? !!win.selected : true
    readOnly: false
    selectByMouse: true
    activeFocusOnPress: true
    inputMethodHints: numeric ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone
    horizontalAlignment: numeric ? TextInput.AlignHCenter : TextInput.AlignLeft
    color: editor.enabled ? editor.editorColors.text : editor.editorColors.disabled
    placeholderTextColor: editor.editorColors.muted
    selectionColor: editor.editorColors.accent
    selectedTextColor: editor.editorColors.onAccent
    font.pixelSize: 13
    background: StudioControlBackground {
        owner: editor
        ink: editor.editorColors
        down: false
        focused: editor.activeFocus
        radius: 8
    }
    function restore() {
        if (!boundToWidget) return
        text = modelValue === undefined || modelValue === null ? "" : String(modelValue)
    }
    function finish() {
        if (!boundToWidget || !dirty) return
        dirty = false
        const id = editingId
        const w = win.store.widget(id)
        if (!w || id !== win.store.selectedWidget) {
            if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
            restore()
            return
        }
        const value = numeric ? EditLogic.integer(text, low, high) : text
        if (value === null) {
            win.store.status = "Valeur invalide : entier entre " + low + " et " + high
            if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
            restore()
            return
        }
        if (["gx", "gy", "gw", "gh"].includes(roleName)) {
            let r = {gx:w.gx, gy:w.gy, gw:w.gw, gh:w.gh}
            r[roleName] = value
            win.store.setGeometry(id, r.gx, r.gy, r.gw, r.gh, true)
        } else win.store.setOption(id, roleName, value)
        if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
        // Reflect the actual accepted geometry, including clamping or collision refusal.
        restore()
    }
    Component.onCompleted: if (boundToWidget) restore()
    onModelValueChanged: if (boundToWidget && !dirty) restore()
    onActiveFocusChanged: {
        if (!boundToWidget) return
        if (activeFocus) {
            editingId = win.store.selectedWidget
            dirty = false
            restore()
            if (numeric) selectAll()
        } else finish()
    }
    onTextEdited: {
        if (!boundToWidget) return
        editingId = win.store.selectedWidget
        dirty = true
        if (typeof win.store.markPendingSave === "function") win.store.markPendingSave()
    }
    onEditingFinished: finish()
    Keys.onEscapePressed: {
        if (!boundToWidget) return
        dirty = false
        if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
        restore()
        if (numeric) selectAll()
    }
    Connections {
        target: (editor.win && editor.win.store) ? editor.win.store : null
        function onSelectedWidgetChanged() {
            if (!editor.boundToWidget) return
            editor.dirty = false
            editor.editingId = editor.win.store.selectedWidget
            editor.restore()
        }
    }
}

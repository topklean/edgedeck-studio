import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Swipe.js" as SwipeLogic

// Sibling of the ListView, not part of its scrolling content.
MouseArea {
    id: gesture
    required property var view
    property var navigation: null
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property bool replyEnabled: false
    property bool pinEnabled: false
    signal replyRequested(string messageId, string sender, string snapshot, bool reaction)
    signal pinRequested(string sender, string snapshot, string systemMessage, string noticeColor)
    property point origin
    property real previousY: 0
    property int axis: 0
    property bool ownsSwipe: false
    property bool followTail: true
    property bool tailQueued: false
    // Count insertions, not the net ListView count (the chat retains 100 rows).
    property int pendingMessages: 0
    onFollowTailChanged: if (followTail) pendingMessages = 0
    function recordMessages(first, last) {
        if (!followTail && last >= first)
            pendingMessages = Math.min(10000, pendingMessages + last - first + 1)
    }
    function resumeLive() {
        pendingMessages = 0
        followTail = true
        scheduleTail()
    }
    property color panelColor: "#121c2c"
    property color textColor: "#e2edf9"
    property color accentColor: "#63e6e2"
    property color borderColor: "#26364d"
    property bool suppressRelease: false
    property string pressedLink: ""
    function messageAt(x, y) {
        if (!view || !view.contentItem || x < 0 || y < 0 || x >= width || y >= height) return null
        const p = view.contentItem.mapFromItem(gesture, x, y)
        const row = view.itemAt(p.x, p.y)
        return row ? row.chatMessage : null
    }
    function linkAtPoint(x, y) {
        const message = messageAt(x, y)
        return message ? message.linkFrom(gesture, x, y) : ""
    }
    function openSelection(x, y) {
        const message = messageAt(x, y)
        if (!message) return false
        // Snapshot: incoming messages, emote loads and list recycling cannot change the selection.
        selection.messageId = message.messageId
        selection.sender = message.senderText
        selection.snapshot = message.bodyText || message.systemMessageText
        selection.systemMessage = message.systemMessageText || ""
        selection.noticeColor = message.noticeTypeText ? String(message.noticeAccentColor) : ""
        followTail = false
        selection.open()
        return true
    }
    anchors.fill: view
    z: 2
    visible: view.visible
    enabled: view.enabled
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    hoverEnabled: true
    cursorShape: !pressed && linkAtPoint(mouseX, mouseY) ? Qt.PointingHandCursor : Qt.ArrowCursor
    preventStealing: false
    function mapped(mouse) {
        return mapToItem(navigation || gesture, mouse.x, mouse.y)
    }
    function scrollBy(delta) {
        if (!Number.isFinite(delta)) return
        const low = view.originY
        const high = low + Math.max(0, view.contentHeight - view.height)
        view.contentY = Math.max(low, Math.min(high, view.contentY + delta))
    }
    function nearEnd() {
        return view.atYEnd || view.contentY >= view.originY + Math.max(0, view.contentHeight - view.height) - 12
    }
    function scheduleTail() {
        if (view.count === 0) { pendingMessages = 0; followTail = true }
        if (!followTail || pressed || selection.visible || tailQueued) return
        tailQueued = true
        Qt.callLater(function() {
            tailQueued = false
            if (followTail && !pressed && !selection.visible && view.count > 0) view.positionViewAtEnd()
        })
    }
    function resetTail() { if (selection && selection.visible) selection.close(); resumeLive() }
    function updateGesture(mouse) {
        const p = mapped(mouse)
        if (axis === 0) {
            axis = SwipeLogic.lockedAxis(axis, p.x-origin.x, p.y-origin.y)
            if (axis === 1 && navigation) ownsSwipe = navigation.beginSwipe(origin)
            if (axis === -1) followTail = false
        }
        if (axis === 1) {
            if (ownsSwipe && navigation) navigation.moveSwipe(p)
        } else if (axis === -1) {
            // Convert using local coordinates: legacy Twitch widgets are scaled.
            scrollBy(previousY - mouse.y)
            previousY = mouse.y
        }
    }
    onPressed: mouse => {
        view.cancelFlick()
        origin = mapped(mouse)
        previousY = mouse.y
        axis = 0
        ownsSwipe = false
        suppressRelease = false
        pressedLink = mouse.button === Qt.LeftButton ? linkAtPoint(mouse.x, mouse.y) : ""
    }
    onPositionChanged: mouse => {
        if (pressed && (pressedButtons & Qt.LeftButton) && !suppressRelease) updateGesture(mouse)
    }
    onPressAndHold: mouse => {
        if (mouse.button === Qt.LeftButton && axis === 0) {
            suppressRelease = true
            if (!openSelection(mouse.x, mouse.y)) suppressRelease = false
        }
    }
    onReleased: mouse => {
        if (suppressRelease) { suppressRelease = false; pressedLink = ""; return }
        if (mouse.button === Qt.RightButton) {
            openSelection(mouse.x, mouse.y)
            return
        }
        updateGesture(mouse)
        const tapLink = axis === 0 && pressedLink && pressedLink === linkAtPoint(mouse.x, mouse.y) ? pressedLink : ""
        pressedLink = ""
        const horizontal = ownsSwipe
        const vertical = axis === -1
        ownsSwipe = false
        axis = 0
        if (vertical) followTail = nearEnd()
        if (horizontal && navigation) navigation.endSwipe()
        if (tapLink) Qt.openUrlExternally(tapLink)
        scheduleTail()
    }
    onCanceled: {
        const horizontal = ownsSwipe
        if (axis === -1) followTail = nearEnd()
        ownsSwipe = false
        axis = 0
        if (horizontal && navigation) navigation.cancelSwipe()
        pressedLink = ""
        scheduleTail()
    }
    onWheel: wheel => {
        if (pressed) { wheel.accepted = true; return }
        const delta = wheel.pixelDelta.y || wheel.angleDelta.y / 3
        if (!delta) { wheel.accepted = false; return }
        followTail = false
        scrollBy(-delta)
        followTail = nearEnd()
        wheel.accepted = true
        scheduleTail()
    }
    Connections {
        target: gesture.view ? gesture.view.model : null
        function onRowsInserted(parentIndex, first, last) {
            gesture.recordMessages(first, last)
        }
        function onModelReset() { gesture.resetTail() }
    }
    // Fixed overlay: no change to the ListView geometry or history position.
    Button {
        id: resumeButton
        z: 3
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        width: Math.min(Math.max(0, gesture.width - 12), implicitWidth)
        height: 32
        visible: gesture.visible && !gesture.followTail && gesture.pendingMessages > 0
                 && !selection.visible && gesture.width > 24 && gesture.height >= height + 6
        enabled: visible
        highlighted: true
        hoverEnabled: true
        padding: 6
        text: gesture.tr("chat.gesture.resumeLive", { count: gesture.pendingMessages > 999 ? "999+" : gesture.pendingMessages }, "\u2193 Reprendre le direct (" + (gesture.pendingMessages > 999 ? "999+" : gesture.pendingMessages) + ")")
        font.pixelSize: 13
        font.bold: true
        onClicked: gesture.resumeLive()
        background: Rectangle {
            radius: 5
            color: resumeButton.down ? Qt.darker(gesture.accentColor, 1.15) : gesture.accentColor
            border.color: resumeButton.activeFocus ? gesture.textColor : gesture.borderColor
            border.width: 1
        }
        contentItem: Text {
            text: resumeButton.text
            font: resumeButton.font
            color: (0.2126 * gesture.accentColor.r + 0.7152 * gesture.accentColor.g + 0.0722 * gesture.accentColor.b > 0.53 ? "#10151d" : "#ffffff")
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
    Popup {
        id: selection
        // Overlay is in window coordinates, not in the scaled legacy page.
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(560, Math.max(0, (parent ? parent.width : 584) - 24))
        height: Math.min(300, Math.max(0, (parent ? parent.height : 324) - 24))
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 12
        property string messageId: ""
        property string sender: ""
        property string snapshot: ""
        property string systemMessage: ""
        property string noticeColor: ""
        property bool copied: false
        onOpened: {
            copied = false
            editor.forceActiveFocus()
            editor.selectAll()
        }
        onClosed: {
            messageId = ""
            snapshot = ""
            sender = ""
            gesture.followTail = gesture.nearEnd()
            gesture.scheduleTail()
        }
        background: Rectangle {
            color: gesture.panelColor
            radius: 8
            border.color: gesture.borderColor
        }
        contentItem: ColumnLayout {
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: gesture.replyEnabled
                    ? gesture.tr("chat.gesture.messageFrom", { sender: selection.sender }, "Message de " + selection.sender)
                    : gesture.tr("chat.gesture.copyMessageFrom", { sender: selection.sender }, "Copier le message de " + selection.sender)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: gesture.accentColor
                font.pixelSize: 16
                font.bold: true
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical.policy: ScrollBar.AsNeeded
                ScrollBar.vertical.interactive: true
                TextArea {
                    id: editor
                    width: scroll.availableWidth
                    text: selection.snapshot
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    readOnly: true
                    selectByMouse: true
                    selectByKeyboard: true
                    persistentSelection: true
                    color: gesture.textColor
                    selectionColor: gesture.accentColor
                    selectedTextColor: gesture.panelColor
                    font.pixelSize: 16
                    background: Rectangle { color: gesture.panelColor; border.color: gesture.borderColor; radius: 4 }
                    // Explicit selection in this popup only: mouse and synthesized touch drags.
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        preventStealing: true
                        cursorShape: Qt.IBeamCursor
                        property int anchorPosition: 0
                        onPressed: mouse => {
                            editor.forceActiveFocus()
                            anchorPosition = editor.positionAt(mouse.x, mouse.y)
                            editor.cursorPosition = anchorPosition
                            editor.deselect()
                        }
                        onPositionChanged: mouse => {
                            if (pressed) {
                                const pos = editor.positionAt(mouse.x, mouse.y)
                                editor.select(Math.min(anchorPosition, pos), Math.max(anchorPosition, pos))
                            }
                        }
                        onDoubleClicked: mouse => {
                            editor.cursorPosition = editor.positionAt(mouse.x, mouse.y)
                            editor.selectWord()
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: selection.copied
                    ? gesture.tr("chat.gesture.copied", null, "Copie demandée au presse-papiers.")
                    : gesture.tr("chat.gesture.selectHint", null, "Glisse sur le texte pour le sélectionner, puis copie.")
                color: gesture.textColor
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.fillWidth: true
                visible: (gesture.replyEnabled && selection.messageId.length > 0) || gesture.pinEnabled
                Button {
                    Layout.fillWidth: true
                    visible: gesture.replyEnabled && selection.messageId.length > 0
                    text: gesture.tr("chat.gesture.reply", null, "Répondre")
                    onClicked: {
                        const id = selection.messageId, sender = selection.sender, body = selection.snapshot
                        selection.close()
                        gesture.replyRequested(id, sender, body, false)
                    }
                }
                Button {
                    Layout.fillWidth: true
                    visible: gesture.replyEnabled && selection.messageId.length > 0
                    text: gesture.tr("chat.gesture.react", null, "Réagir")
                    onClicked: {
                        const id = selection.messageId, sender = selection.sender, body = selection.snapshot
                        selection.close()
                        gesture.replyRequested(id, sender, body, true)
                    }
                }
                Button {
                    Layout.fillWidth: true
                    visible: gesture.pinEnabled
                    text: gesture.tr("chat.gesture.pin", null, "Épingler")
                    onClicked: {
                        const sender = selection.sender, body = selection.snapshot
                        const sysMsg = selection.systemMessage, nCol = selection.noticeColor
                        selection.close()
                        gesture.pinRequested(sender, body, sysMsg, nCol)
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Button {
                    text: gesture.tr("chat.gesture.copySelection", null, "Copier la sélection")
                    enabled: editor.selectedText.length > 0
                    onClicked: { editor.copy(); selection.copied = true }
                }
                Button {
                    text: gesture.tr("chat.gesture.copyAll", null, "Tout copier")
                    onClicked: { editor.selectAll(); editor.copy(); selection.copied = true }
                }
                Item { Layout.fillWidth: true }
                Button { text: gesture.tr("chat.gesture.close", null, "Fermer"); onClicked: selection.close() }
            }
        }
    }
    Component.onCompleted: scheduleTail()
    Component.onDestruction: if (ownsSwipe && navigation) navigation.cancelSwipe()
}

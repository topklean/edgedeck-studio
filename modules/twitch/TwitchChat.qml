import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../core"
import "../../design/Tokens.js" as Tokens

Rectangle {
    id: chatPane
    required property var page
    property alias gestures: chatGestures
    readonly property bool keyboardVisible: composer.keyboardVisible
    readonly property var toolbar: page.toolbarItem
    readonly property var messages: page.chatMessages
    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
    width: page.chatPaneWidth
    visible: page.chatVisible; enabled: page.chatVisible
    radius: 0; color: page.shade("#121c2c","panel")
    border.width: 0; border.color: page.shade("#453477","border")
    clip: true
    Item {
        id: messagesArea
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: composer.top; margins: 5 }
        clip: true
        ListView {
            id: chatList
            // Avoid covering chat messages if a narrow split places the bar across the divider.
            readonly property real toolbarClearance: page.toolbarShown && (page.toolbarPinned || toolbar.y <= toolbar.minY + 8) && toolbar.x + toolbar.width > chatPane.x ? Math.max(0, toolbar.y + toolbar.height + (page.toolbarPinned ? 1 : 4) - parent.y) : 0
            anchors { top: parent.top; topMargin: toolbarClearance; bottom: parent.bottom; left: parent.left; right: parent.right }
            model: page.ownChannel ? page.ownChatModel : messages
            clip: true; spacing: 3
            flickableDirection: Flickable.VerticalFlick; boundsBehavior: Flickable.StopAtBounds
            interactive: false
            onVisibleChanged: if (visible && chatGestures) chatGestures.scheduleTail()
            onCountChanged: if (chatGestures) chatGestures.scheduleTail()
            onHeightChanged: if (chatGestures) chatGestures.scheduleTail()
            onContentHeightChanged: if (chatGestures) chatGestures.scheduleTail()
            onModelChanged: if (chatGestures) chatGestures.resetTail()
            delegate: Rectangle {
                id: msg
                property alias chatMessage: messageColumn
                required property string messageId
                required property string replySender
                required property string sender
                required property string body
                required property string stamp
                required property string nameColor
                required property string fragmentsJson
                required property string badgesJson
                width: chatList.width; height: messageColumn.implicitHeight + 8; radius: Tokens.compactRadius; color: page.shade("#192437","surface")
                ChatMessageContent {
                    id: messageColumn
                    linkColor: page.shade("#63e6e2","accent")
                    x: 6; y: 4; width: Math.max(0, parent.width - 12); spacing: 2
                    messageId: msg.messageId; replySenderText: msg.replySender
                    senderText: msg.sender; bodyText: msg.body; stampText: msg.stamp
                    fragmentsJson: msg.fragmentsJson; badgesJson: msg.badgesJson
                    senderColor: msg.nameColor; bodyColor: page.shade("#e2edf9","text"); stampColor: page.shade("#8193ad","muted")
                    nameSize: 12; bodySize: 14; stampSize: 10
                }
            }
        }
        ChatGesture { id: chatGestures; i18n: page ? page.i18n : null; replyEnabled: composer.available; onReplyRequested: (id, sender, snapshot, reaction) => composer.openFor(id, sender, snapshot, reaction); view: chatList; navigation: page.navigation; panelColor: page.shade("#121c2c","panel"); textColor: page.shade("#e2edf9","text"); accentColor: page.shade("#63e6e2","accent"); borderColor: page.shade("#26364d","border") }
        Column {
            anchors.centerIn: chatList
            width: Math.max(0, chatList.width - 16)
            visible: chatList.visible && chatList.count === 0
            spacing: 6
            Text {
                width: parent.width
                text: (page && typeof page.tr === "function") ? page.tr("twitch.chat.empty", null, "Les nouveaux messages apparaîtront ici.\nAppui long sur un message pour répondre.") : "Les nouveaux messages apparaîtront ici.\nAppui long sur un message pour répondre."
                color: page.shade("#8193ad","muted")
                font.pixelSize: 13
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                width: parent.width
                readonly property string statusLine: page ? (page.ownChannel ? (page.ownChatStatus || "") : (page.chatStatus || "")) : ""
                visible: statusLine.length > 0
                text: statusLine
                color: page.shade("#8193ad","muted")
                opacity: 0.8
                font.pixelSize: 11
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
            }
        }
    }
    ChatComposer {
        id: composer; page: chatPane.page
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    }
}

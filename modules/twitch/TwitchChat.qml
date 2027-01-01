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
        readonly property real toolbarClearance: page.toolbarShown && (page.toolbarPinned || toolbar.y <= toolbar.minY + 8) && toolbar.x + toolbar.width > chatPane.x ? Math.max(0, toolbar.y + toolbar.height + (page.toolbarPinned ? 1 : 4) - y) : 0
        readonly property var activePinned: page && page.pinnedMessage ? page.pinnedMessage : null
        property bool pinnedExpanded: false
        onActivePinnedChanged: pinnedExpanded = false

        Rectangle {
            id: pinnedBanner
            objectName: "twitchPinnedBanner"
            visible: !!messagesArea.activePinned
            anchors { top: parent.top; topMargin: messagesArea.toolbarClearance; left: parent.left; right: parent.right }
            height: visible ? (pinnedRow.implicitHeight + 12) : 0
            radius: Tokens.compactRadius
            color: page.shade("#1d2940", "surface")
            border.width: 1
            border.color: messagesArea.activePinned && messagesArea.activePinned.noticeColor
                ? messagesArea.activePinned.noticeColor
                : page.shade("#63e6e2", "accent")
            clip: true
            z: 3

            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 3
                color: pinnedBanner.border.color
            }

            RowLayout {
                id: pinnedRow
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 9; rightMargin: 6; topMargin: 6 }
                spacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        Text {
                            text: "📌 " + (messagesArea.activePinned && messagesArea.activePinned.announcement
                                ? ((page && typeof page.tr === "function") ? page.tr("twitch.chat.pinnedAnnouncement", null, "Annonce") : "Annonce")
                                : ((page && typeof page.tr === "function") ? page.tr("twitch.chat.pinnedLabel", null, "Épinglé") : "Épinglé"))
                            color: pinnedBanner.border.color
                            font.pixelSize: 10
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !!(messagesArea.activePinned && messagesArea.activePinned.sender)
                            text: messagesArea.activePinned ? messagesArea.activePinned.sender : ""
                            color: page.shade("#e2edf9", "text")
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: {
                            const p = messagesArea.activePinned
                            if (!p) return ""
                            if (p.body && p.systemMessage && p.body !== p.systemMessage) return p.systemMessage + " — " + p.body
                            return p.body || p.systemMessage || ""
                        }
                        color: page.shade("#e2edf9", "text")
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        maximumLineCount: messagesArea.pinnedExpanded ? 6 : 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                MouseArea {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Layout.alignment: Qt.AlignTop
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (page && typeof page.clearPinnedMessage === "function") page.clearPinnedMessage()
                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: page.shade("#8193ad", "muted")
                        font.pixelSize: 15
                        font.bold: true
                    }
                }
            }

            MouseArea {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: parent.right; rightMargin: 32 }
                cursorShape: Qt.PointingHandCursor
                onClicked: messagesArea.pinnedExpanded = !messagesArea.pinnedExpanded
            }
        }

        ListView {
            id: chatList
            anchors {
                top: pinnedBanner.visible ? pinnedBanner.bottom : parent.top
                topMargin: pinnedBanner.visible ? 4 : messagesArea.toolbarClearance
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }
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
                property string noticeType: ""
                property string systemMessage: ""
                property string noticeColor: ""
                readonly property bool isNotice: noticeType.length > 0 || systemMessage.length > 0
                readonly property color resolvedNoticeColor: noticeColor.length > 0 ? noticeColor : "#9146ff"
                width: chatList.width; height: messageColumn.implicitHeight + 8; radius: Tokens.compactRadius
                color: isNotice ? Qt.tint(page.shade("#192437","surface"), Qt.rgba(resolvedNoticeColor.r, resolvedNoticeColor.g, resolvedNoticeColor.b, 0.14)) : page.shade("#192437","surface")
                clip: true

                Rectangle {
                    visible: msg.isNotice
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: 3
                    color: msg.resolvedNoticeColor
                }

                ChatMessageContent {
                    id: messageColumn
                    linkColor: page.shade("#63e6e2","accent")
                    x: msg.isNotice ? 9 : 6; y: 4; width: Math.max(0, parent.width - (msg.isNotice ? 15 : 12)); spacing: 2
                    messageId: msg.messageId; replySenderText: msg.replySender
                    noticeTypeText: msg.noticeType; systemMessageText: msg.systemMessage; noticeAccentColor: msg.resolvedNoticeColor
                    senderText: msg.sender; bodyText: msg.body; stampText: msg.stamp
                    fragmentsJson: msg.fragmentsJson; badgesJson: msg.badgesJson
                    senderColor: msg.nameColor; bodyColor: page.shade("#e2edf9","text"); stampColor: page.shade("#8193ad","muted")
                    nameSize: 12; bodySize: 14; stampSize: 10
                }
            }
        }
        ChatGesture {
            id: chatGestures
            i18n: page ? page.i18n : null
            replyEnabled: composer.available
            pinEnabled: true
            onReplyRequested: (id, sender, snapshot, reaction) => composer.openFor(id, sender, snapshot, reaction)
            onPinRequested: (sender, snapshot, sysMsg, nCol) => {
                if (page && typeof page.pinChatMessage === "function") page.pinChatMessage(sender, snapshot, sysMsg, nCol)
            }
            view: chatList; navigation: page.navigation
            panelColor: page.shade("#121c2c","panel"); textColor: page.shade("#e2edf9","text")
            accentColor: page.shade("#63e6e2","accent"); borderColor: page.shade("#26364d","border")
        }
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

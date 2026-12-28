import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core" as CoreUi
import "../design/Tokens.js" as Tokens
import "../design" as Design
Rectangle {
    id: chat
    required property var theme
    property var i18n: null
    property var navigation: null
    property var messages
    property string channel: ""
    property string status: ""
    color:Tokens.widgetFill(theme, theme.panel, false); border.color:theme.border; border.width:Tokens.widgetBorder(theme, 1, false); radius:Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height); clip:true
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: chat.border.width
        radius: Math.max(0, chat.radius - chat.border.width)
        ColumnLayout {
            anchors.fill:parent; anchors.margins:8; spacing:4
        Text { Layout.fillWidth:true; text:"CHAT " + (chat.channel?"#"+chat.channel:""); color:chat.theme.secondary; font.bold:true; font.pixelSize:14; textFormat:Text.PlainText; elide:Text.ElideRight }
        Text { Layout.fillWidth:true; text:chat.status; color:chat.theme.muted; font.pixelSize:11; textFormat:Text.PlainText; elide:Text.ElideRight }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0
            ListView {
                id:list; anchors.fill:parent; clip:true; model:chat.messages; spacing:3
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                onCountChanged: if (chatGestures) chatGestures.scheduleTail()
                onHeightChanged: if (chatGestures) chatGestures.scheduleTail()
                onContentHeightChanged: if (chatGestures) chatGestures.scheduleTail()
                onModelChanged: if (chatGestures) chatGestures.resetTail()
                delegate: Rectangle {
                    id: chatRow
                    property alias chatMessage: message
                    required property string sender; required property string body; required property string stamp; required property string nameColor
                    required property string replySender
                    required property string fragmentsJson
                    required property string badgesJson
                    width:list.width; height:message.implicitHeight+8; color:chat.theme.surface; radius:4
                    CoreUi.ChatMessageContent {
                        id: message
                        linkColor: chat.theme.accent
                        x: 4; y: 4; width: Math.max(0, parent.width - 8); spacing: 2
                        replySenderText: chatRow.replySender
                        senderText: chatRow.sender; bodyText: chatRow.body; stampText: chatRow.stamp
                        fragmentsJson: chatRow.fragmentsJson; badgesJson: chatRow.badgesJson
                        senderColor: chatRow.nameColor; bodyColor: chat.theme.text; stampColor: chat.theme.muted
                        nameSize: 11; bodySize: 13; stampSize: 10
                    }
                }
            }
            CoreUi.ChatGesture { id: chatGestures; i18n: chat.i18n; view: list; navigation: chat.navigation; panelColor: chat.theme.panel; textColor: chat.theme.text; accentColor: chat.theme.accent; borderColor: chat.theme.border }
        }
        }
    }
    onChannelChanged: if (chatGestures) chatGestures.resetTail()
}

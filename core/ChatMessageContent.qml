import QtQuick
import QtQuick.Layouts
import "ChatIcons.js" as Icons

Column {
    id: content
    property string messageId: ""
    property string replySenderText: ""
    property string systemMessageText: ""
    property string noticeTypeText: ""
    property color noticeAccentColor: "#9146ff"
    property string senderText: ""
    property string bodyText: ""
    property string stampText: ""
    property string fragmentsJson: "[]"
    property string badgesJson: "[]"
    property color senderColor: "#b7a0ff"
    property color bodyColor: "#e2edf9"
    property color linkColor: "#63e6e2"
    property color stampColor: "#8193ad"
    property int nameSize: 12
    property int bodySize: 14
    property int stampSize: 10
    readonly property int badgeSize: Math.max(12, Math.round(nameSize * 1.15))
    readonly property var pieces: Icons.parseList(fragmentsJson)
    readonly property var emoteSources: Icons.emoteUrls(pieces)
    readonly property var badgeSources: Icons.parseList(badgesJson).filter(Icons.badgeUrl).slice(0, 20)
    property int imageRevision: 0
    function refreshImages() { imageRevision++ }
    function linkFrom(item, x, y) {
        const p = bodyLabel.mapFromItem(item, x, y)
        if (p.x < 0 || p.y < 0 || p.x >= bodyLabel.width || p.y >= bodyLabel.height) return ""
        return Icons.urlFromAnchor(bodyLabel.linkAt(p.x, p.y))
    }
    spacing: 2

    Text {
        width: content.width
        visible: content.systemMessageText.length > 0
        text: content.systemMessageText
        textFormat: Text.PlainText
        color: content.noticeAccentColor
        font.pixelSize: Math.max(11, content.nameSize)
        font.bold: true
        wrapMode: Text.Wrap
        height: visible ? implicitHeight : 0
    }
    Text {
        width: content.width; visible: content.replySenderText.length > 0
        text: "↪ " + content.replySenderText; textFormat: Text.PlainText
        color: content.stampColor; font.pixelSize: content.stampSize; elide: Text.ElideRight
        height: visible ? implicitHeight : 0
    }
    RowLayout {
        width: content.width
        visible: content.senderText.length > 0 || content.badgeSources.length > 0
        height: visible ? implicitHeight : 0
        spacing: 4
        Row {
            spacing: 2
            // Reserve room for sender/time, even with many badges in narrow widgets.
            Layout.maximumWidth: Math.max(0, content.width * 0.45)
            clip: true
            Repeater {
                model: content.badgeSources
                Image {
                    required property string modelData
                    source: modelData
                    width: status === Image.Error ? 0 : content.badgeSize
                    height: content.badgeSize
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: true
                }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: content.senderText
            textFormat: Text.PlainText
            color: content.senderColor
            font.pixelSize: content.nameSize
            font.bold: true
            elide: Text.ElideRight
        }
        Text {
            text: content.stampText
            textFormat: Text.PlainText
            color: content.stampColor
            font.pixelSize: content.stampSize
        }
    }

    // Invisible probes keep the plain emote name visible until its image is ready.
    // Failed downloads never make the text of the message disappear.
    Item {
        width: 0; height: 0; visible: false
        Repeater {
            id: probes
            model: content.emoteSources
            onItemAdded: Qt.callLater(content.refreshImages)
            onItemRemoved: Qt.callLater(content.refreshImages)
            Image {
                required property string modelData
                source: modelData
                asynchronous: true
                cache: true
                onStatusChanged: Qt.callLater(content.refreshImages)
            }
        }
    }
    Text {
        id: bodyLabel
        width: content.width
        visible: content.bodyText.length > 0 || content.systemMessageText.length === 0
        height: visible ? implicitHeight : 0
        textFormat: Text.StyledText
        wrapMode: Text.Wrap
        linkColor: content.linkColor
        color: content.bodyColor
        font.pixelSize: content.bodySize
        text: {
            content.imageRevision
            let ready = ({})
            for (let i = 0; i < probes.count; ++i) {
                let image = probes.itemAt(i)
                if (image && image.status === Image.Ready) {
                    ready[image.modelData] = {
                        width: image.sourceSize.width,
                        height: image.sourceSize.height
                    }
                }
            }
            return Icons.render(content.pieces, content.bodyText, ready, content.bodySize * 1.55, Math.max(0, content.width - 8))
        }
    }
}

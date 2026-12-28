import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../core" as CoreUi
import "../design/Tokens.js" as Tokens
Item {
    id: page
    property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    property var navigation: null
    function shade(original,role) { return Tokens.shade(theme, original, role) }
    property var streamData: ({})
    property var chatModel
    property string chatStatus: ""
    property string chatChannel: ""
    onChatChannelChanged: if (chatGestures) chatGestures.resetTail()
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: page.now = new Date() }
    function val(k) { return streamData[k] === undefined || streamData[k] === null ? "—" : String(streamData[k]) }
    function duration() {
        if (!streamData.started) return "—"
        let s = Math.max(0, Math.floor((now.getTime()-Date.parse(streamData.started))/1000))
        if (!isFinite(s)) return "—"
        return Math.floor(s/3600)+"h "+String(Math.floor(s/60)%60).padStart(2,"0")+"m"
    }
    component CompactMetric: Rectangle {
        id: tile
        property string label: ""
        property string value: "—"
        property string detail: ""
        property color accent: page.shade("#63e6e2","accent")
        property var history: []
        property real historyMax: 1
        radius: 10; color: page.shade("#121c2c","panel"); border.color: page.shade("#26364d","border")
        Text { x: 12; y: 9; text: tile.label; color: tile.accent; font.pixelSize: 13; font.bold: true }
        Text { x: 12; y: 28; width: tile.history.length ? tile.width * 0.53 : tile.width - 24; text: tile.value; color: page.shade("#f1f6ff","text"); font.pixelSize: 32; font.bold: true; elide: Text.ElideRight }
        Text { x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 9; width: parent.width - 24; text: tile.detail; color: page.shade("#9baec8","muted"); font.pixelSize: 12; elide: Text.ElideRight }
        Item {
            visible: tile.history.length > 0
            anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 28; bottom: parent.bottom; bottomMargin: 26 }
            width: parent.width * 0.40
            Row {
                anchors.fill: parent; spacing: 1
                Repeater {
                    model: tile.history
                    Rectangle {
                        required property var modelData
                        width: Math.max(1, (parent.width - tile.history.length + 1) / Math.max(1, tile.history.length))
                        height: Math.max(1, parent.height * Math.min(1, modelData / Math.max(1, tile.historyMax)))
                        y: parent.height - height; color: tile.accent; opacity: 0.8
                    }
                }
            }
        }
    }
    // Explicit geometry: no competition between the chat and the metric cards.
    Item {
        id: stats
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: Math.round((parent.width - 12) * 0.60)
        Rectangle {
            id: banner
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 58; radius: 10; color: page.shade("#1c1835","panel"); border.color: page.shade("#453477","border")
            RowLayout {
                anchors.fill: parent; anchors.margins: 12; spacing: 12
                Text { text: page.streamData.status === "live" ? page.tr("page.twitch.live", null, "● EN DIRECT") : "TWITCH"; color: page.shade("#b7a0ff","secondary"); font.pixelSize: 16; font.bold: true }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text { text: page.streamData.channel || page.tr("page.twitch.disconnectedChannel", null, "Chaîne non connectée"); textFormat: Text.PlainText; color: page.shade("#f1eaff","text"); font.pixelSize: 15; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                    Text { text: page.streamData.title || page.streamData.message || ""; textFormat: Text.PlainText; color: page.shade("#b5aacc","muted"); font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                }
                Text { text: page.streamData.category || ""; textFormat: Text.PlainText; color: page.shade("#b5aacc","muted"); font.pixelSize: 13; Layout.maximumWidth: 150; elide: Text.ElideRight }
            }
        }
        GridLayout {
            anchors { top: banner.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom }
            columns: 2; columnSpacing: 10; rowSpacing: 10
            CompactMetric { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1; label: page.tr("page.twitch.viewersLabel", null, "VIEWERS"); value: page.val("viewers"); detail: page.tr("page.twitch.viewersDetail", null, "Instantané Helix • 30 s"); accent: page.shade("#b7a0ff","secondary"); history: page.streamData.history || []; historyMax: Math.max(1, page.streamData.peak || 1) }
            CompactMetric { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1; label: page.tr("widget.metric.peakLabel", null, "PIC OBSERVÉ"); value: page.val("peak"); detail: page.tr("widget.metric.sessionCollected", null, "Session collectée"); accent: "#ffbc74" }
            CompactMetric { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1; label: page.tr("widget.metric.averageLabel", null, "MOYENNE OBSERVÉE"); value: page.val("average"); detail: page.tr("widget.metric.samples", { count: page.val("samples") }, page.val("samples") + " échantillons"); accent: page.shade("#63e6e2","accent") }
            CompactMetric { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; Layout.preferredHeight: 1; label: page.tr("widget.metric.durationLabel", null, "DURÉE LIVE"); value: page.duration(); detail: page.tr("page.twitch.durationDetail", null, "Depuis le début du stream"); accent: "#7de1a2" }
        }
    }
    Rectangle {
        id: chat
        anchors { left: stats.right; leftMargin: 12; right: parent.right; top: parent.top; bottom: parent.bottom }
        radius: 10; color: page.shade("#121c2c","panel"); border.color: page.shade("#453477","border")
        Item {
            anchors.fill: parent; anchors.margins: 12
            RowLayout {
                id: chatHeader
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 23
                Text { text: page.tr("page.twitch.chatTitle", null, "CHAT TWITCH"); color: page.shade("#b7a0ff","secondary"); font.pixelSize: 16; font.bold: true }
                Item { Layout.fillWidth: true }
                Text { text: page.chatChannel ? "#" + page.chatChannel : page.tr("page.twitch.readOnly", null, "LECTURE SEULE"); textFormat: Text.PlainText; color: page.shade("#8193ad","muted"); font.pixelSize: 12; elide: Text.ElideRight; Layout.maximumWidth: 170 }
            }
            Text {
                id: status
                anchors { left: parent.left; right: parent.right; top: chatHeader.bottom; topMargin: 3 }
                height: 20; text: page.chatStatus || page.tr("page.twitch.connecting", null, "Connexion…"); textFormat: Text.PlainText; color: page.shade("#9baec8","muted"); font.pixelSize: 12; elide: Text.ElideRight
            }
            ListView {
                id: chatList
                anchors { top: status.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom }
                clip: true; spacing: 5; model: page.chatModel; flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: false
                onCountChanged: if (chatGestures) chatGestures.scheduleTail()
                onHeightChanged: if (chatGestures) chatGestures.scheduleTail()
                onContentHeightChanged: if (chatGestures) chatGestures.scheduleTail()
                onModelChanged: if (chatGestures) chatGestures.resetTail()
                delegate: Rectangle {
                    id: messageRow
                    property alias chatMessage: messageColumn
                    required property string sender
                    required property string body
                    required property string stamp
                    required property string nameColor
                    required property string replySender
                    required property string fragmentsJson
                    required property string badgesJson
                    width: chatList.width; height: messageColumn.implicitHeight + 10
                    radius: 5; color: page.shade("#192437","surface")
                    CoreUi.ChatMessageContent {
                        id: messageColumn
                        linkColor: page.shade("#63e6e2","accent")
                        x: 8; y: 5; width: Math.max(0, parent.width - 16); spacing: 3
                        replySenderText: messageRow.replySender
                        senderText: messageRow.sender; bodyText: messageRow.body; stampText: messageRow.stamp
                        fragmentsJson: messageRow.fragmentsJson; badgesJson: messageRow.badgesJson
                        senderColor: messageRow.nameColor; bodyColor: page.shade("#e2edf9","text"); stampColor: page.shade("#8193ad","muted")
                        nameSize: 13; bodySize: 15; stampSize: 11
                    }
                }
            }
            CoreUi.ChatGesture { id: chatGestures; i18n: page.i18n; view: chatList; navigation: page.navigation; panelColor: page.shade("#121c2c","panel"); textColor: page.shade("#e2edf9","text"); accentColor: page.shade("#63e6e2","accent"); borderColor: page.shade("#26364d","border") }
            Text {
                anchors.centerIn: chatList; width: chatList.width - 20
                visible: chatList.count === 0
                text: page.tr("page.twitch.chatEmpty", null, "Les nouveaux messages apparaîtront ici.\nGlisse horizontalement pour changer de page.")
                color: page.shade("#8193ad","muted"); font.pixelSize: 14; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            }
        }
    }
}

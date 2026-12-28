import QtQuick
import QtQuick.Layouts
import "../core"
import "../design/Tokens.js" as Tokens
import "../design" as Design

Item {
    id: widget
    required property var media
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    required property string kind
    property string label: ""
    property int valueSize: 24
    property var navigation: null
    property bool preview: false
    property bool frameless: false
    readonly property bool grouped: kind === "media_controls"
    readonly property bool infoOnly: kind === "media_info"
    readonly property var player: media ? media.player : null
    clip: true
    Loader {
        anchors.fill: parent
        sourceComponent: widget.grouped || widget.infoOnly ? group : single
    }
    Component {
        id: single
        MediaButton {
            frameless:widget.frameless; media:widget.media; theme:widget.theme; i18n:widget.i18n; preview:widget.preview; navigation:widget.navigation
            action:widget.kind === "media_next" ? "next" : widget.kind === "media_previous" ? "previous" : "toggle"
        }
    }
    Component {
        id: group
        Rectangle {
            id: groupCard
            color: widget.frameless ? widget.theme.panel : Tokens.widgetFill(widget.theme, widget.theme.panel, false); border.color:widget.theme.border; border.width:Tokens.widgetBorder(widget.theme, 1, widget.frameless); radius:widget.frameless ? Tokens.sectionRadius : Tokens.familyRadius(widget.theme, "widgetShape", Tokens.sectionRadius, width, height); clip:true
            Design.EdgeRoundedClip {
                anchors.fill: parent
                anchors.margins: groupCard.border.width
                radius: Math.max(0, groupCard.radius - groupCard.border.width)
                ColumnLayout {
                    anchors.fill:parent; anchors.margins:6; spacing:4
                    Item {
                        Layout.fillWidth:true; Layout.fillHeight:true
                        Layout.minimumHeight: 0
                        RowLayout {
                            anchors.fill:parent; spacing:6
                            visible:!widget.infoOnly
                            MediaButton { Layout.fillWidth:true; Layout.fillHeight:true; media:widget.media; theme:widget.theme; i18n:widget.i18n; action:"previous"; preview:widget.preview; navigation:widget.navigation }
                            MediaButton { Layout.fillWidth:true; Layout.fillHeight:true; Layout.preferredWidth: 140; media:widget.media; theme:widget.theme; i18n:widget.i18n; action:"toggle"; preview:widget.preview; navigation:widget.navigation }
                            MediaButton { Layout.fillWidth:true; Layout.fillHeight:true; media:widget.media; theme:widget.theme; i18n:widget.i18n; action:"next"; preview:widget.preview; navigation:widget.navigation }
                        }
                        Column {
                            visible:widget.infoOnly
                            anchors.fill:parent; spacing:2
                            Text { width:parent.width; text:widget.label || (widget.player ? widget.player.trackTitle || widget.player.identity : widget.tr("widget.media.none", null, "Aucun média")); color:widget.theme.text; font.pixelSize:Math.min(widget.valueSize,parent.height*0.45); elide:Text.ElideRight; textFormat:Text.PlainText }
                            Text { width:parent.width; text:widget.player ? [widget.player.trackArtist,widget.player.identity].filter(x=>x).join(" · ") : "MPRIS"; color:widget.theme.muted; font.pixelSize:Math.min(widget.valueSize*0.65,parent.height*0.3); elide:Text.ElideRight; textFormat:Text.PlainText }
                        }
                        SwipeSurface { navigation:widget.infoOnly && !widget.preview ? widget.navigation : null }
                    }
                    Text {
                        visible:!widget.infoOnly
                        Layout.fillWidth:true; Layout.maximumHeight: Math.max(12,widget.height*0.25)
                        text:widget.label || (widget.player ? [widget.player.trackTitle,widget.player.trackArtist].filter(x=>x).join(" · ") || widget.player.identity : widget.tr("widget.media.none", null, "Aucun média"))
                        color:widget.theme.text; font.pixelSize: Math.min(widget.valueSize, Math.max(10,widget.height*0.17)); elide:Text.ElideRight; horizontalAlignment:Text.AlignHCenter; textFormat:Text.PlainText
                        SwipeSurface { navigation:widget.preview ? null : widget.navigation }
                    }
                }
            }
        }
    }
}

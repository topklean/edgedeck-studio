import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../widgets" as Widgets

// Deliberately no service, node, monitor, audio source or persistent setter.
// This is an appearance sample; only local mute state can be changed.
Rectangle {
    id: sample
    required property var theme
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    property var names: ["Master", "Music", "Discord", "Micro"]
    property real stripWidth: 90
    property bool compact: false
    color: theme.bg; radius: 6; clip: true
    Flickable {
        id: scroller
        anchors.fill: parent; anchors.margins: 4
        contentWidth: Math.max(width, strips.width); contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds; clip: true
        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
        onContentWidthChanged: contentX = Math.max(0, Math.min(contentX, contentWidth-width))
        Row {
            id: strips
            height: Math.max(0, scroller.height-10); spacing: 5
            Repeater {
                model: sample.names
                Rectangle {
                    id: strip
                    required property int index
                    required property string modelData
                    readonly property real fraction: [1,.65,.84,.76][index%4]
                    property bool muted: false
                    width: sample.stripWidth; height: strips.height
                    radius: Tokens.familyRadius(sample.theme,"widgetShape",Tokens.audioCoqueStripRadius,width,height)
                    color: Tokens.widgetFill(sample.theme,sample.theme.surface,false)
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 5; spacing: 4
                        Text { Layout.fillWidth:true; text:strip.modelData; color:sample.theme.text; font.pixelSize:12; elide:Text.ElideRight; horizontalAlignment:Text.AlignHCenter; textFormat:Text.PlainText }
                        Text { Layout.fillWidth:true; text:Math.round(strip.fraction*100)+" %"; color:sample.theme.accent; font.pixelSize:16; font.bold:true; horizontalAlignment:Text.AlignHCenter }
                        Item {
                            id: trackArea
                            Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight: 40
                            readonly property string style: sample.theme.sliderHandleStyle || "original"
                            readonly property bool pro: Tokens.audioProStyle(style)
                            readonly property real knobHeight: Tokens.audioFaderHandleHeight(style,height,sample.compact)
                            readonly property real travel: Math.max(0,height-knobHeight)
                            Item {
                                id: fader
                                width: parent.width - (sample.theme.audioPeakMeter ? Tokens.audioMeterWidth + Tokens.audioMeterGap : 0); height: parent.height
                                Design.EdgeSliderTrack {
                                    anchors.horizontalCenter:parent.horizontalCenter; y:trackArea.knobHeight/2
                                    width:Tokens.audioFaderTrackWidth(sample.theme,trackArea.style); height:trackArea.travel
                                    vertical:true; fraction:strip.fraction; consoleTrack:trackArea.pro
                                    audioFace:true; softFill:trackArea.style === "soft-b"
                                    radius:Tokens.familyRadius(sample.theme,"sliderShape",trackArea.style === "soft-b" ? width/2 : Tokens.audioTrackRadius,width,height)
                                    color:sample.theme.border; fillColor:sample.theme.accent
                                }
                                Design.EdgeSliderHandle {
                                    anchors.horizontalCenter:parent.horizontalCenter
                                    y:(1-strip.fraction)*trackArea.travel
                                    handleStyle:trackArea.style; height:trackArea.knobHeight
                                    width:Tokens.audioFaderHandleWidth(trackArea.style,height,sample.compact)
                                    radius:Tokens.familyRadius(sample.theme,"sliderShape",trackArea.style === "soft-b" ? 6 : Tokens.audioHandleRadius,width,height)
                                    color:trackArea.pro?"transparent":Tokens.sliderInk(sample.theme,trackArea.style === "soft-b" ? sample.theme.border : sample.theme.text)
                                    border.color:sample.theme.border; accentColor:sample.theme.accent
                                    markColor:sample.theme.sliderStyle === "muted" ? sample.theme.bg : sample.theme.panel
                                }
                            }
                            Design.EdgeStereoMeter {
                                anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                                width:Tokens.audioMeterWidth; height:trackArea.travel
                                visible:!!sample.theme.audioPeakMeter
                                mode:2; active:visible && !strip.muted
                                levels:[[.68,.52],[.92,.74],[0,0],[.4,.62]][strip.index%4].map(v => v * strip.fraction)
                                idleColor:sample.theme.border; labelColor:sample.theme.muted
                                i18n:sample.i18n
                            }
                        }
                        Widgets.AudioMuteButton {
                            Layout.fillWidth:true; Layout.preferredHeight:28
                            theme:sample.theme; muted:strip.muted; i18n:sample.i18n
                            onClicked:strip.muted=!strip.muted
                        }
                    }
                }
            }
        }
        Text {
            anchors.centerIn:parent; visible:sample.names.length===0
            text:sample.tr("studio.audioPreview.empty", null, "Aucune piste affichée"); color:sample.theme.muted; font.pixelSize:12
        }
    }
}

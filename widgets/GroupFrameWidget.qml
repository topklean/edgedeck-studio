import QtQuick
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "GroupFrame.js" as GroupFrame

Design.EdgeSurface {
    id: frame
    required property var theme
    property string label: ""
    property string preferencesJson: "{}"
    property string titleVAlign: ""
    property int valueSize: 16
    property bool frameless: false
    property bool preview: false

    readonly property var prefs: JSON.parse(GroupFrame.preferences(preferencesJson))
    readonly property color rawFillColor: prefs.bgColor.length > 0 ? prefs.bgColor : theme.surface
    readonly property real fillAlpha: Math.max(0, Math.min(1, prefs.bgOpacity / 100))
    readonly property color strokeTint: prefs.borderColor.length > 0 ? prefs.borderColor : theme.border
    readonly property color titleTint: prefs.textColor.length > 0 ? prefs.textColor : theme.text
    readonly property bool showTitle: prefs.showTitle !== false
    readonly property string effectiveVAlign: titleVAlign === "top" || titleVAlign === "center" || titleVAlign === "bottom" ? titleVAlign : "top"
    readonly property string displayTitle: label || (preview ? "Groupe" : "")
    readonly property int titlePixelSize: Math.max(10, Math.min(36, Math.round(valueSize * 0.72)))

    radius: frameless ? Tokens.widgetRadius : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    color: Qt.rgba(rawFillColor.r, rawFillColor.g, rawFillColor.b, fillAlpha)
    border.color: strokeTint
    border.width: Tokens.widgetBorder(theme, 1, frameless)
    clip: true

    Design.EdgeRoundedClip {
        id: clippedContent
        anchors.fill: parent
        anchors.margins: frame.border.width
        radius: Math.max(0, frame.radius - frame.border.width)
        readonly property int cornerInsetX: Math.min(Math.round(width * 0.16), Math.max(0, Math.round(radius * 0.35)))

        Text {
            id: frameTitle
            objectName: "groupFrameTitle"
            visible: frame.showTitle && frame.displayTitle.length > 0
            anchors {
                left: parent.left
                right: parent.right
                top: frame.effectiveVAlign === "top" ? parent.top : undefined
                verticalCenter: frame.effectiveVAlign === "center" ? parent.verticalCenter : undefined
                bottom: frame.effectiveVAlign === "bottom" ? parent.bottom : undefined
                leftMargin: Math.max(8, clippedContent.cornerInsetX)
                rightMargin: Math.max(8, clippedContent.cornerInsetX)
                topMargin: frame.effectiveVAlign === "top" ? 6 : 0
                bottomMargin: frame.effectiveVAlign === "bottom" ? 6 : 0
            }
            text: frame.displayTitle
            color: frame.titleTint
            font.pixelSize: frame.titlePixelSize
            font.bold: true
            horizontalAlignment: Text.AlignLeft
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }
}

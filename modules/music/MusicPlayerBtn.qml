import QtQuick
import QtQuick.Controls

// Unified minimalist ghost/pill button for the music player.
Button {
    id: pbtn
    required property var theme
    property bool preview: false
    property bool activeState: false
    property bool primary: false
    property bool danger: false
    property string tip: ""
    property int btnSize: 26
    property string glyph: ""
    property int glyphSize: 14
    readonly property color accentCol: theme.accent
    readonly property color textCol: theme.text
    readonly property color borderCol: theme.border
    property color glyphColor: primary
        ? (theme.black || "#070a10")
        : danger
            ? "#ef7777"
            : activeState
                ? theme.accent
                : theme.muted
    property string caption: ""
    property int captionSize: 10
    property bool captionBold: primary || activeState || danger
    property color captionColor: primary
        ? (theme.black || "#070a10")
        : danger
            ? "#ef7777"
            : activeState
                ? theme.accent
                : theme.text
    readonly property bool isTextBtn: caption.length > 0
    implicitWidth: isTextBtn ? Math.max(btnSize + 14, captionMetrics.implicitWidth + 16) : btnSize
    implicitHeight: btnSize
    leftPadding: isTextBtn ? 7 : 0
    rightPadding: isTextBtn ? 7 : 0
    topPadding: 0
    bottomPadding: 0
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    Accessible.name: tip.length > 0 ? tip : caption
    Text {
        id: captionMetrics
        visible: false
        text: pbtn.caption
        font.pixelSize: pbtn.captionSize
        font.bold: pbtn.captionBold
        textFormat: Text.PlainText
    }
    contentItem: Item {
        MusicIconGlyph {
            visible: !pbtn.isTextBtn && pbtn.glyph.length > 0
            anchors.centerIn: parent
            width: pbtn.glyphSize
            height: pbtn.glyphSize
            name: pbtn.glyph
            ink: pbtn.glyphColor
        }
        Text {
            visible: pbtn.isTextBtn
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: pbtn.caption
            color: pbtn.captionColor
            font.pixelSize: pbtn.captionSize
            font.bold: pbtn.captionBold
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }
    background: Rectangle {
        radius: pbtn.isTextBtn ? 6 : (height / 2)
        color: pbtn.primary
            ? (pbtn.down ? Qt.darker(pbtn.accentCol, 1.15) : pbtn.accentCol)
            : pbtn.danger
                ? Qt.rgba(0.94, 0.47, 0.47, pbtn.hovered ? 0.24 : 0.14)
                : pbtn.activeState
                    ? Qt.rgba(pbtn.accentCol.r, pbtn.accentCol.g, pbtn.accentCol.b, 0.18)
                    : pbtn.down
                        ? Qt.rgba(pbtn.accentCol.r, pbtn.accentCol.g, pbtn.accentCol.b, 0.22)
                        : pbtn.hovered
                            ? Qt.rgba(pbtn.textCol.r, pbtn.textCol.g, pbtn.textCol.b, 0.09)
                            : "transparent"
        border.width: (pbtn.primary || pbtn.activeState || pbtn.danger || pbtn.hovered || pbtn.isTextBtn) ? 1 : 0
        border.color: pbtn.danger
            ? "#ef7777"
            : (pbtn.primary || pbtn.activeState || pbtn.hovered)
                ? Qt.rgba(pbtn.accentCol.r, pbtn.accentCol.g, pbtn.accentCol.b, pbtn.primary ? 1 : 0.55)
                : Qt.rgba(pbtn.borderCol.r, pbtn.borderCol.g, pbtn.borderCol.b, 0.6)
    }
    ToolTip {
        id: pbtnTip
        visible: pbtn.hovered && pbtn.tip.length > 0 && !pbtn.preview
        delay: 350
        text: pbtn.tip
        background: Rectangle {
            color: pbtn.theme.panel
            border.width: 1
            border.color: pbtn.theme.border
            radius: 5
        }
        contentItem: Text {
            text: pbtnTip.text
            color: pbtn.theme.text
            font.pixelSize: 10
            textFormat: Text.PlainText
        }
    }
}

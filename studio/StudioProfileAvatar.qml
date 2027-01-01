import QtQuick
import QtQuick.Effects
import "../design" as Design
import "StudioPalette.js" as StudioPalette

Rectangle {
    id: root
    property string iconId: ""
    property string avatarPath: ""
    property string avatarVersion: ""
    property var colors: null
    property real iconRatio: 0.58
    property bool accentBackground: true
    property real cornerRadius: Math.max(6, Math.round(Math.min(width, height) * 0.30))

    readonly property var resolvedColors: colors ? colors : StudioPalette.forItem(root)
    readonly property bool hasAvatarPath: typeof avatarPath === "string" && avatarPath.trim().length > 0
    readonly property string avatarSource: hasAvatarPath
        ? ("file://" + avatarPath.trim() + (avatarVersion ? ("?v=" + encodeURIComponent(avatarVersion)) : ""))
        : ""
    readonly property bool showPhoto: hasAvatarPath && photoImg.status !== Image.Error
    readonly property url iconSource: (typeof iconId === "string" && iconId.trim().length > 0)
        ? Qt.resolvedUrl("icons/pages/" + iconId.trim() + ".svg")
        : Qt.resolvedUrl("icons/actions/profile.svg")

    radius: cornerRadius
    color: showPhoto ? resolvedColors.surface : (accentBackground ? resolvedColors.accent : resolvedColors.surface)
    border.width: showPhoto ? 1 : 0
    border.color: resolvedColors.border

    Design.EdgeRoundedClip {
        anchors.fill: parent
        visible: root.showPhoto
        radius: root.radius

        Image {
            id: photoImg
            anchors.fill: parent
            source: root.avatarSource
            sourceSize: Qt.size(256, 256)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            smooth: true
            mipmap: true
        }
    }

    Image {
        anchors.centerIn: parent
        visible: !root.showPhoto
        width: Math.max(12, Math.round(Math.min(root.width, root.height) * root.iconRatio))
        height: width
        source: root.iconSource
        sourceSize: Qt.size(Math.max(24, width * 2), Math.max(24, height * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        layer.enabled: visible
        layer.effect: MultiEffect {
            colorization: 1
            colorizationColor: root.accentBackground ? root.resolvedColors.onAccent : root.resolvedColors.text
            autoPaddingEnabled: false
        }
    }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import "../../design/Tokens.js" as Tokens

Rectangle {
    id: avatar
    required property var page
    property string channel: ""
    readonly property bool offline: page.profileOffline(channel)
    opacity: offline ? Tokens.offlineAvatarOpacity : 1
    color: page.shade("#344361","surface"); radius: Tokens.avatarRadius; clip: true
    Text {
        anchors.centerIn: parent
        text: avatar.channel ? avatar.channel.charAt(0).toUpperCase() : "?"
        color: page.shade("#e2edf9","text"); font.bold: true; font.pixelSize: Math.round(avatar.height * 0.48)
        visible: picture.status !== Image.Ready
    }
    Image {
        id: picture; anchors.fill: parent
        source: page.profileAvatar(avatar.channel)
        sourceSize.width: 96; sourceSize.height: 96
        asynchronous: true; cache: true
        fillMode: Image.PreserveAspectCrop
        visible: status === Image.Ready
        layer.enabled: avatar.offline
        layer.effect: MultiEffect { saturation: -1.0; autoPaddingEnabled: false }
    }
}

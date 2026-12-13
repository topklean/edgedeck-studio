import QtQuick
import QtQuick.Effects
import "Tokens.js" as Tokens

Image {
    id: glyph
    required property var appearance
    sourceSize: Qt.size(48,48)
    fillMode: Image.PreserveAspectFit
    layer.enabled: appearance && appearance.iconColor !== undefined && appearance.iconColor !== "original"
    layer.effect: MultiEffect {
        colorization: 1
        colorizationColor: Tokens.iconInk(glyph.appearance, glyph.appearance.text)
        autoPaddingEnabled: false
    }
}

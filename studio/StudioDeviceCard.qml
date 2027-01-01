import QtQuick
import "StudioPalette.js" as StudioPalette

// Shared visual card container for all device types (Displays, Stream Decks, Cameras)
// in the Devices left rail. Single source of truth for radius, border intensity,
// hover/selected fill, and disabled dimming.
Rectangle {
    id: card
    property var colors: StudioPalette.fallback
    property bool isSelected: false
    property bool isEnabled: true
    property bool hovered: false
    property bool pressed: false

    radius: 10
    opacity: isEnabled ? 1.0 : (isSelected ? 0.60 : 0.45)
    color: pressed ? colors.pressed
        : isSelected ? colors.selected
        : hovered ? colors.hover
        : colors.surface
    readonly property color subtleBorder: (typeof colors.border === "string" && colors.border.length === 7 && typeof colors.text === "string" && colors.text.length === 7)
        ? StudioPalette.mix(colors.border, colors.text, 0.22)
        : colors.border

    border.width: isSelected ? 2 : 1
    border.color: isSelected ? colors.accent : subtleBorder
}

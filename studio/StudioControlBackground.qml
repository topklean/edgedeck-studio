import QtQuick
import "StudioPalette.js" as StudioPalette

// Paint only. The native control owns input, focus and sizing.
Rectangle {
    required property var owner
    required property var ink
    property bool selected: false
    property bool flat: false
    property bool outlined: !flat
    property bool focused: owner.visualFocus
    property bool down: owner.down
    readonly property bool showFocus: owner.enabled && focused
    radius: 6
    color: StudioPalette.controlFill(ink, owner.enabled, down, selected, owner.hovered, flat)
    border.width: showFocus ? 2 : outlined ? 1 : 0
    border.color: showFocus || (selected && owner.enabled) ? ink.focus : ink.border
}

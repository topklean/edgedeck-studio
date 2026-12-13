import QtQuick
import "Tokens.js" as Tokens

// Visual only. The caller's Button keeps focus, accessibility and gestures.
EdgeSurface {
    id: face
    property color normalColor: "transparent"
    property color pressedColor: normalColor
    property color selectedColor: normalColor
    property bool pressed: false
    property bool selected: false
    property bool selectedFirst: false
    property var appearance: null
    property real baseRadius: Tokens.buttonRadius
    property color filledColor: normalColor
    property color strokeColor: "transparent"
    property color outlineColor: strokeColor
    property int strokeWidth: 0
    property bool focused: false
    readonly property bool outlined: !!appearance && appearance.buttonStyle === "outline"
    readonly property color restColor: Tokens.buttonFill(appearance, normalColor, filledColor)
    radius: Tokens.buttonRadiusFor(appearance, baseRadius, width, height)
    color: selectedFirst && selected ? selectedColor : pressed ? pressedColor : selected ? selectedColor : restColor
    border.width: outlined ? Math.max(1, strokeWidth) : strokeWidth
    border.color: outlined && !focused ? outlineColor : strokeColor
}

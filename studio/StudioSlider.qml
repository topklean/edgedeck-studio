import QtQuick
import QtQuick.Controls
import "StudioPalette.js" as StudioPalette

// Horizontal editor sliders; logic and commits remain in the callers.
Slider {
    id: control
    readonly property var editorColors: StudioPalette.forItem(control)
    implicitHeight:32
    leftPadding:8; rightPadding:8; topPadding:4; bottomPadding:4
    hoverEnabled:true
    background:Rectangle {
        x:control.leftPadding; y:control.topPadding+(control.availableHeight-height)/2
        implicitWidth:100; implicitHeight:6
        width:control.availableWidth; height:6; radius:3
        color:control.editorColors.surface
        border.width:1; border.color:control.editorColors.border
        Rectangle { width:control.visualPosition*parent.width; height:parent.height; radius:3; color:control.editorColors.accent; opacity:control.enabled?1:.45 }
    }
    handle:Rectangle {
        x:control.leftPadding+control.visualPosition*Math.max(0,control.availableWidth-width)
        y:control.topPadding+(control.availableHeight-height)/2
        implicitWidth:16; implicitHeight:16; radius:8
        color:control.enabled?control.editorColors.onAccent:control.editorColors.muted
        border.color:control.visualFocus?control.editorColors.text:control.editorColors.accent
        border.width:2
    }
}

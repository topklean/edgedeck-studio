import QtQuick
import QtQuick.Effects

// Visual-only rounded clipping container. Only activates GPU layers when
// visible, sized and rounded (radius > 0.5) so square shapes stay zero-cost.
Item {
    id: clipBox
    property real radius: 0
    property bool clipEnabled: true
    readonly property real effectiveRadius: Math.max(0, Math.min(radius, Math.min(width, height) / 2))
    readonly property bool maskActive: clipEnabled && effectiveRadius > 0.5 && visible && width > 0 && height > 0
    default property alias contentData: inner.data
    clip: true

    Item {
        id: inner
        anchors.fill: parent
        clip: true
        layer.enabled: clipBox.maskActive
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: clipMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
            autoPaddingEnabled: false
        }
    }

    Rectangle {
        id: clipMask
        anchors.fill: parent
        radius: clipBox.effectiveRadius
        color: "#ffffff"
        visible: false
        layer.enabled: clipBox.maskActive
        layer.smooth: true
    }
}
